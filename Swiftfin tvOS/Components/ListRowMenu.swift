//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

struct ListRowMenu<Content: View, Subtitle: View>: View {

    private let title: Text
    private let subtitle: Subtitle?
    private let content: () -> Content

    @ContentBuilder
    var body: some View {
        Menu(content: content) {
            buttonView
        }
        .menuStyle(.button)
        .buttonStyle(.card)
        .listRowInsets(.zero)
    }

    @ContentBuilder
    private var buttonView: some View {
        HStack {
            title
                .foregroundStyle(.white)
                .padding(.leading, 4)

            Spacer()

            if let subtitle {
                subtitle
                    .foregroundStyle(.secondary)
            }

            Image(systemName: "chevron.up.chevron.down")
                .font(.body.weight(.regular))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .listRowBackground(Color.clear)
    }
}

// MARK: - Initializers

/// Base initializer
extension ListRowMenu where Subtitle == Text? {

    init(
        _ title: Text,
        @ContentBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = nil
        self.content = content
    }

    init(
        _ title: Text,
        subtitle: Text?,
        @ContentBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.content = content
    }

    init(
        _ title: Text,
        subtitle: String?,
        @ContentBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle.map { Text($0) }
        self.content = content
    }

    init(
        _ title: String,
        @ContentBuilder content: @escaping () -> Content
    ) {
        self.title = Text(title)
        self.subtitle = nil
        self.content = content
    }

    init(
        _ title: String,
        subtitle: String?,
        @ContentBuilder content: @escaping () -> Content
    ) {
        self.title = Text(title)
        self.subtitle = subtitle.map { Text($0) }
        self.content = content
    }

    init(
        _ title: String,
        subtitle: Text?,
        @ContentBuilder content: @escaping () -> Content
    ) {
        self.title = Text(title)
        self.subtitle = subtitle
        self.content = content
    }
}

/// Custom view subtitles
extension ListRowMenu {

    init(
        _ title: String,
        @ContentBuilder subtitle: @escaping () -> Subtitle,
        @ContentBuilder content: @escaping () -> Content
    ) {
        self.title = Text(title)
        self.subtitle = subtitle()
        self.content = content
    }

    init(
        _ title: Text,
        @ContentBuilder subtitle: @escaping () -> Subtitle,
        @ContentBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle()
        self.content = content
    }
}

/// Initialize from a CaseIterable Enum
extension ListRowMenu where Subtitle == Text, Content == AnyView {

    init<ItemType>(
        _ title: String,
        selection: Binding<ItemType>
    ) where ItemType: CaseIterable & Displayable & Hashable,
        ItemType.AllCases: RandomAccessCollection {
        self.title = Text(title)
        self.subtitle = Text(selection.wrappedValue.displayTitle)
        self.content = {
            Picker(title, selection: selection) {
                ForEach(Array(ItemType.allCases), id: \.self) { option in
                    Text(option.displayTitle).tag(option)
                }
            }
            .eraseToAnyView()
        }
    }
}
