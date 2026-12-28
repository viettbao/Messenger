import SwiftUI

struct QuickSwitcherView: View {
    @Bindable var store: WorkspaceStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var query = ""
    @State private var selectedIndex = 0
    @State private var providerFilter: MessagingProviderID? = nil
    @FocusState private var isFocused: Bool

    private var matches: [WorkspaceConversation] {
        let items = WorkspaceInbox.sorted(store.quickSwitchConversations, query: query)
        if let providerFilter {
            return Array(items.filter { $0.id.account.provider == providerFilter }.prefix(query.isEmpty ? 8 : Int.max))
        }
        return Array(items.prefix(query.isEmpty ? 8 : Int.max))
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.xl, style: .continuous)
        return VStack(spacing: 0) {
            // Search Input Row
            HStack(spacing: 10) {
                SolarIcon(name: .magnifier, size: 17)
                    .foregroundStyle(ObsidianTokens.primaryAccent(colorScheme))

                TextField(store.l10n.searchUI.jumpToConversation, text: $query)
                    .textFieldStyle(.plain)
                    .font(.googleSans(size: 14, weight: .regular))
                    .foregroundStyle(ObsidianTokens.onSurface(colorScheme))
                    .focused($isFocused)
                    .onChange(of: query) { _, _ in
                        selectedIndex = 0
                    }
                    .onSubmit {
                        let list = matches
                        guard !list.isEmpty else { return }
                        let idx = min(max(0, selectedIndex), list.count - 1)
                        store.selectQuickSwitchConversation(list[idx])
                        store.showQuickSwitcher = false
                    }

                keycap("⌘K")
                Button {
                    store.showQuickSwitcher = false
                } label: {
                    keycap("Esc")
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 16)
            .frame(height: 52)

            Rectangle()
                .fill(ObsidianTokens.outlineVariant(colorScheme))
                .frame(height: 1)

            // Provider Filter Pills
            if store.connectedProviders.count > 1 {
                HStack(spacing: 6) {
                    filterPill(title: store.l10n.filterAll, isSelected: providerFilter == nil) {
                        providerFilter = nil
                        selectedIndex = 0
                    }
                    ForEach(store.connectedProviders) { provider in
                        filterPill(title: provider.title, isSelected: providerFilter == provider) {
                            providerFilter = provider
                            selectedIndex = 0
                        }
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }

            // Results List
            CustomScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    if !matches.isEmpty {
                        Text(store.l10n.isVietnamese ? "ĐOẠN CHAT GẦN ĐÂY" : "RECENT CONVERSATIONS")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .tracking(0.6)
                            .foregroundStyle(ObsidianTokens.outline(colorScheme))
                            .padding(.horizontal, 12)
                            .padding(.top, 4)
                            .padding(.bottom, 4)
                    }
                    if matches.isEmpty {
                        Text(store.l10n.chat.noMatchingConversations)
                            .font(.googleSans(size: 13))
                            .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                            .padding(.vertical, 36)
                    } else {
                        ForEach(Array(matches.enumerated()), id: \.element.id) { idx, item in
                            QuickSwitcherRow(
                                thread: item.conversation,
                                provider: item.id.account.provider,
                                isHighlighted: idx == selectedIndex
                            ) {
                                store.selectQuickSwitchConversation(item)
                                store.showQuickSwitcher = false
                            }
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
            }
            .frame(height: 300)

            Rectangle()
                .fill(ObsidianTokens.outlineVariant(colorScheme))
                .frame(height: 1)

            // Footer Keyboard Hints
            HStack(spacing: 14) {
                HStack(spacing: 5) {
                    keycap("↑↓")
                    Text(store.l10n.isVietnamese ? "Di chuyển" : "Navigate")
                        .font(.googleSans(size: 11.5, weight: .medium))
                        .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                }
                HStack(spacing: 5) {
                    keycap("↵")
                    Text(store.l10n.isVietnamese ? "Chọn" : "Open")
                        .font(.googleSans(size: 11.5, weight: .medium))
                        .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                }
                Spacer()
                Text(store.l10n.isVietnamese ? "Tìm kiếm toàn cục" : "Global search")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(ObsidianTokens.outline(colorScheme))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(ObsidianTokens.surfaceLowest(colorScheme).opacity(0.6))
        }
        .frame(width: 580)
        .background(ObsidianTokens.surfaceLow(colorScheme), in: shape)
        .overlay {
            shape.strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
        }
        .clipShape(shape)
        .shadow(color: .black.opacity(0.28), radius: 16, y: 8)
        .onKeyPress(.upArrow) {
            if selectedIndex > 0 { selectedIndex -= 1 }
            return .handled
        }
        .onKeyPress(.downArrow) {
            if selectedIndex + 1 < matches.count { selectedIndex += 1 }
            return .handled
        }
        .onAppear {
            selectedIndex = 0
            isFocused = true
        }
    }

    private func filterPill(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.googleSans(size: 12, weight: .medium))
                .foregroundStyle(isSelected ? ObsidianTokens.onPrimaryContainer : ObsidianTokens.onSurfaceVariant(colorScheme))
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(
                    isSelected ? ObsidianTokens.primaryContainer : ObsidianTokens.surfaceContainer(colorScheme),
                    in: Capsule()
                )
                .overlay {
                    if !isSelected {
                        Capsule().strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                    }
                }
        }
        .buttonStyle(.plain)
    }

    private func keycap(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .medium, design: .monospaced))
            .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                ObsidianTokens.surfaceHigh(colorScheme),
                in: RoundedRectangle(cornerRadius: ObsidianTokens.Radius.sm, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: ObsidianTokens.Radius.sm, style: .continuous)
                    .strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
            }
    }
}

private struct QuickSwitcherRow: View {
    let thread: Conversation
    let provider: MessagingProviderID
    var isHighlighted: Bool = false
    let onSelect: () -> Void

    @State private var isHovering = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.regular, style: .continuous)
        HStack(spacing: 12) {
            ConversationAvatarView(
                urlString: thread.avatarURL,
                title: thread.title,
                members: thread.avatarMembers,
                size: 36,
                memberCount: thread.memberCount
            )
            .providerBadgeCutout(
                provider: provider,
                markSize: 14,
                offset: CGSize(width: 13, height: 13),
                gap: 1.2
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(thread.title)
                    .font(.googleSans(size: 13.5, weight: .semibold))
                    .foregroundStyle(ObsidianTokens.onSurface(colorScheme))
                    .lineLimit(1)
                let subtitle = thread.snippet.isEmpty ? provider.title : "\(provider.title) · \(thread.snippet)"
                Text(subtitle)
                    .font(.googleSans(size: 12))
                    .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                    .lineLimit(1)
            }
            Spacer()
            if isHighlighted {
                Text("↵")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(ObsidianTokens.onSurface(colorScheme))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        ObsidianTokens.surfaceHigh(colorScheme),
                        in: RoundedRectangle(cornerRadius: ObsidianTokens.Radius.sm, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: ObsidianTokens.Radius.sm, style: .continuous)
                            .strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                    }
            } else if thread.isUnread {
                Circle()
                    .fill(ObsidianTokens.primaryContainer)
                    .frame(width: 8, height: 8)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            (isHighlighted || isHovering) ? ObsidianTokens.surfaceContainer(colorScheme) : Color.clear,
            in: shape
        )
        .overlay {
            if isHighlighted {
                shape.strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
            }
        }
        .contentShape(shape)
        .onHover { isHovering = $0 }
        .onTapGesture(perform: onSelect)
    }
}
