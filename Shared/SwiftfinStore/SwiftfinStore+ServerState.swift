//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import CoreStore
import FactoryKit
import Foundation
import JellyfinAPI
import Pulse

extension SwiftfinStore.State {

    struct Server: Hashable, Identifiable, Codable {

        @available(*, message: "Use connections instead")
        let urls: Set<URL>
        @available(*, message: "Use connections instead")
        let currentURL: URL
        let name: String
        let id: String
        let userIDs: [String]

        /// - Note: Since this is created from a server, it does not
        ///         have a user access token.
        var client: JellyfinClient {
            JellyfinClient(
                configuration: .swiftfinConfiguration(url: effectiveServerURL),
                sessionConfiguration: .swiftfin,
                sessionDelegate: URLSessionProxyDelegate(logger: NetworkLogger.swiftfin())
            )
        }
    }
}

extension ServerState {

    var activeServerConnection: ServerConnection? {
        get {
            let connections = serverConnections
            let activeConnectionID = ServerConnectionStorage.activeConnectionID(serverID: id)

            if activeConnectionID.isNotEmpty,
               let connection = connections.first(where: { $0.id == activeConnectionID })
            {
                return connection
            }

            let normalizedCurrentURL = currentURL.normalizedServerConnectionURL ?? currentURL
            return connections.first { $0.url == normalizedCurrentURL } ?? connections.first
        }
        nonmutating set {
            ServerConnectionStorage.setActiveConnectionID(newValue?.id ?? .empty, serverID: id)
        }
    }

    /// Deletes the model that this state represents and
    /// all settings from `StoredValues`.
    func delete() throws {
        let users = StoredValues[.User.users]
            .filter { $0.serverID == id }

        for user in users {
            try AnyStoredData.deleteAll(ownerID: user.id)
        }
        try AnyStoredData.deleteAll(ownerID: id)
        ServerConnectionStorage.invalidate(serverID: id)
        UserDefaults.userSuite(id: id).removeAll()

        var storedUsers = StoredValues[.User.users]
        storedUsers.removeAll { $0.serverID == id }
        StoredValues[.User.users] = storedUsers

        var servers = StoredValues[.Server.servers]
        servers.removeAll { $0.id == id }
        StoredValues[.Server.servers] = servers

        for user in users {
            UserDefaults.userSuite(id: user.id).removeAll()
        }
    }

    var effectiveServerURL: URL {
        activeServerConnection?.url ?? currentURL
    }

    func ensureServerConnections() -> [ServerConnection] {
        let connections = ServerConnectionStorage.connections(serverID: id)
        guard connections.isEmpty else { return ServerConnection.ordered(connections) }

        let defaultConnections = defaultServerConnections
        serverConnections = defaultConnections
        return defaultConnections
    }

    func getPublicSystemInfo() async throws -> PublicSystemInfo {

        let request = Paths.getPublicSystemInfo
        let response = try await client.send(request)

        return response.value
    }

    func hasServerConnection(url: URL) -> Bool {
        let normalizedURL = url.normalizedServerConnectionURL ?? url
        return serverConnections.contains { $0.url == normalizedURL }
    }

    var isAutoSwitchEnabled: Bool {
        get {
            StoredValues[.Server.isAutoSwitchEnabled(id: id)]
        }
        nonmutating set {
            StoredValues[.Server.isAutoSwitchEnabled(id: id)] = newValue
        }
    }

    /// The oldest server release Swiftfin supports. This is lower than the
    /// SDK's generated API version (`client.version`), which tracks the
    /// newest Jellyfin release rather than a compatibility floor.
    static let minimumSupportedVersion: JellyfinClient.Version = "10.11.0"

    var isVersionCompatible: Bool {
        let publicInfo = StoredValues[.Server.publicInfo(id: self.id)]

        if let version = publicInfo.version {
            return JellyfinClient.Version(stringLiteral: version).majorMinor >= Self.minimumSupportedVersion.majorMinor
        } else {
            return false
        }
    }

    var serverConnections: [ServerConnection] {
        get {
            let connections = ServerConnectionStorage.connections(serverID: id)

            guard connections.isNotEmpty else {
                // Without saved connections the defaults are derived from the server's
                // URLs; build them once per URL set so their IDs stay stable.
                return ServerConnectionStorage.defaultConnections(
                    serverID: id,
                    signature: ([currentURL] + urls.sorted(using: \.absoluteString)).map(\.absoluteString)
                ) {
                    defaultServerConnections
                }
            }

            return ServerConnection.ordered(connections)
        }
        nonmutating set {
            ServerConnectionStorage.setConnections(
                ServerConnection.ordered(newValue, preservingOrder: true),
                serverID: id
            )
        }
    }

    var splashScreenImageSource: ImageSource {
        ImageSource(url: client.url(with: Paths.getSplashscreen()))
    }

    private var defaultServerConnections: [ServerConnection] {
        let urls = [currentURL] + self.urls
            .subtracting([currentURL])
            .sorted(using: \.absoluteString)

        return urls.enumerated().map { index, url in
            let normalizedURL = url.normalizedServerConnectionURL ?? url

            return ServerConnection(
                id: UUID().uuidString,
                name: url == currentURL ? L10n.currentURL : normalizedURL.absoluteString,
                url: normalizedURL,
                interface: .any,
                priority: index
            )
        }
    }

    @MainActor
    func updateServerInfo() async throws {
        let servers = StoredValues[.Server.servers]
        guard let currentServer = servers.first(where: { $0.id == id }) else { return }

        let publicInfo = try await getPublicSystemInfo()
        let updatedName = publicInfo.serverName ?? currentServer.name

        let updatedServer = ServerState(
            urls: currentServer.urls,
            currentURL: currentServer.currentURL,
            name: updatedName,
            id: currentServer.id,
            userIDs: currentServer.userIDs
        )

        StoredValues[.Server.servers] = servers.map { $0.id == id ? updatedServer : $0 }
        StoredValues[.Server.publicInfo(id: currentServer.id)] = publicInfo
    }
}

/// Image URLs resolve the server's active connection on every poster redraw, and
/// each read went to the persistent store. The connections and the active
/// connection ID change only through `ServerState`, which writes through this
/// type, so they are kept in memory per server and refreshed on every write.
private enum ServerConnectionStorage {

    private static let lock = NSLock()

    private nonisolated(unsafe) static var connections: [String: [ServerConnection]] = [:]
    private nonisolated(unsafe) static var activeConnectionIDs: [String: String] = [:]
    private nonisolated(unsafe) static var defaultConnections: [String: (signature: [String], connections: [ServerConnection])] = [:]

    static func defaultConnections(
        serverID: String,
        signature: [String],
        make: () -> [ServerConnection]
    ) -> [ServerConnection] {
        lock.lock()
        let cached = defaultConnections[serverID]
        lock.unlock()

        if let cached, cached.signature == signature {
            return cached.connections
        }

        let connections = make()

        lock.lock()
        defaultConnections[serverID] = (signature, connections)
        lock.unlock()

        return connections
    }

    static func connections(serverID: String) -> [ServerConnection] {
        lock.lock()
        let cached = connections[serverID]
        lock.unlock()

        if let cached {
            return cached
        }

        let stored = StoredValues[.Server.connections(id: serverID)]

        lock.lock()
        connections[serverID] = stored
        lock.unlock()

        return stored
    }

    static func setConnections(_ newValue: [ServerConnection], serverID: String) {
        StoredValues[.Server.connections(id: serverID)] = newValue

        lock.lock()
        connections[serverID] = newValue
        lock.unlock()
    }

    static func activeConnectionID(serverID: String) -> String {
        lock.lock()
        let cached = activeConnectionIDs[serverID]
        lock.unlock()

        if let cached {
            return cached
        }

        let stored = StoredValues[.Server.activeConnectionID(id: serverID)]

        lock.lock()
        activeConnectionIDs[serverID] = stored
        lock.unlock()

        return stored
    }

    static func setActiveConnectionID(_ newValue: String, serverID: String) {
        StoredValues[.Server.activeConnectionID(id: serverID)] = newValue

        lock.lock()
        activeConnectionIDs[serverID] = newValue
        lock.unlock()
    }

    static func invalidate(serverID: String) {
        lock.lock()
        connections[serverID] = nil
        activeConnectionIDs[serverID] = nil
        defaultConnections[serverID] = nil
        lock.unlock()
    }
}
