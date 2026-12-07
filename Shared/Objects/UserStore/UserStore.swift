//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Combine
import Foundation
import JellyfinAPI

@MainActor
final class UserStore {

    struct RequestToken {

        fileprivate let storeID: UUID
        fileprivate let revision: UInt64
    }

    enum Change {

        case updated(UserDto)
        case deleted(String)
    }

    enum StoreError: Error {

        case invalidSession
        case invalidUserID
        case userUnavailable
    }

    private let id = UUID()
    private var revision: UInt64 = 0
    private var records: [String: UserRecord] = [:]
    private var deletedIDs: Set<String> = []
    private let changeSubject = PassthroughSubject<Change, Never>()

    private(set) var isActive = true

    /// Fork: Jellyfin formats the same user ID with or without dashes depending on the
    /// endpoint (`AuthenticateByName` and some `/Users/Me` replies use dashes, `/Users/{id}`
    /// does not). Compare and key users by this form so one account is one record.
    nonisolated static func canonicalID(_ id: String) -> String {
        id.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacing("-", with: "")
            .lowercased()
    }

    nonisolated static func isSameUser(_ lhs: String?, _ rhs: String?) -> Bool {
        guard let lhs, let rhs else { return false }

        return canonicalID(lhs) == canonicalID(rhs)
    }

    var changes: AnyPublisher<Change, Never> {
        changeSubject.eraseToAnyPublisher()
    }

    func record(for value: UserDto) throws -> UserRecord {
        guard isActive else { throw StoreError.invalidSession }
        guard let rawID = value.id, !rawID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw StoreError.invalidUserID
        }

        let id = Self.canonicalID(rawID)

        if let record = records[id] {
            return record
        }

        let record = UserRecord(id: rawID, value: deletedIDs.contains(id) ? nil : value)
        records[id] = record

        return record
    }

    func beginRequest() throws -> RequestToken {
        guard isActive else { throw StoreError.invalidSession }

        revision += 1

        return RequestToken(storeID: id, revision: revision)
    }

    @discardableResult
    func merge(_ value: UserDto, token: RequestToken) throws -> UserRecord {
        guard isActive, token.storeID == id else { throw StoreError.invalidSession }

        let record = try record(for: value)
        guard !deletedIDs.contains(Self.canonicalID(record.id)) else { throw StoreError.userUnavailable }

        if record.replace(with: value, revision: token.revision) {
            changeSubject.send(.updated(value))
        }

        return record
    }

    func receive(_ message: OutboundWebSocketMessage) throws {
        guard isActive else { throw StoreError.invalidSession }

        switch message {
        case let .userUpdatedMessage(message):
            guard let value = message.data else { return }

            try merge(value, token: beginRequest())

        case let .userDeletedMessage(message):
            guard let id = message.data else { return }

            delete(id: id)

        default:
            break
        }
    }

    func delete(id: String) {
        let canonicalID = Self.canonicalID(id)

        guard isActive,
              !canonicalID.isEmpty,
              deletedIDs.insert(canonicalID).inserted else { return }

        records[canonicalID]?.invalidate()
        changeSubject.send(.deleted(id))
    }

    func invalidate() {
        guard isActive else { return }

        isActive = false
        records.values.forEach { $0.invalidate() }
        records.removeAll()
        changeSubject.send(completion: .finished)
    }
}
