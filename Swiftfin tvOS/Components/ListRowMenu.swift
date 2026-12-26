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
                .foregroundStyle(.primary)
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

extension ListRowMenu where Subtitle == Text {

    init(
        _ title: some Displayable,
        subtitle: any Displayable? = nil,
        @ContentBuilder content: @escaping () -> Content
    ) {
        self.title = title.displayText
        self.subtitle = subtitle?.displayText
        self.content = content
    }
}

/// Custom view subtitles
extension ListRowMenu {

    init(
        _ title: some Displayable,
        @ContentBuilder subtitle: @escaping () -> Subtitle,
        @ContentBuilder content: @escaping () -> Content
    ) {
        self.title = title.displayText
        self.subtitle = subtitle()
        self.content = content
    }
}

extension ListRowMenu where Subtitle == Text {

    init<SelectionValue>(
        _ title: some Displayable,
        selection: Binding<SelectionValue>
    ) where SelectionValue: CaseIterable & Displayable & Hashable,
        Content == Picker<Text, SelectionValue, _CaseIterablePickerContent<SelectionValue>> {
        self.init(title, subtitle: selection.wrappedValue) {
            Picker(title, selection: selection)
        }
    }
}
