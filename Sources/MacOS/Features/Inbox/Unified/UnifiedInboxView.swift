import SwiftUI

struct UnifiedInboxView: View {
    @Bindable var store: WorkspaceStore
    var onCollapseChatList: (() -> Void)? = nil
    @FocusState private var searchFocused: Bool
    @State private var scrollMetrics = ScrollMetricsModel()
    @State private var deletion: WorkspaceConversation?
    @State private var blocking: WorkspaceConversation?
    @State private var menuConversationID: WorkspaceConversationID?
    @Environment(AppActionMenuController.self) private var actionMenu
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.liquidGlassEnabled) private var liquidGlassEnabled

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                HStack(alignment: .center, spacing: 8) {
                    Text(store.allInboxTitle)
                        .font(.googleSans(size: 18, weight: .semibold))
                        .foregroundStyle(ObsidianTokens.onSurface(colorScheme))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .layoutPriority(1)
                    Spacer(minLength: 8)
                    HStack(spacing: 8) {
                        InboxSyncButton(
                            state: store.unifiedRecoveryState,
                            l10n: store.l10n,
                            onSync: { store.syncConnectedProviders() },
                            onReconnectExpired: { store.signOutExpiredProviders() }
                        )
                        UnifiedNewChatButton(store: store)
                        if store.selectedConversationID != nil, let onCollapseChatList {
                            InboxCollapseButton(action: onCollapseChatList)
                        }
                    }
                }
                HStack(spacing: 8) {
                    SolarIcon(name: .magnifier, size: 15)
                        .foregroundStyle(ObsidianTokens.outline(colorScheme))
                    TextField(store.l10n.chat.searchConversations, text: $store.unifiedSearch)
                        .textFieldStyle(.plain)
                        .font(.googleSans(size: 13))
                        .foregroundStyle(ObsidianTokens.onSurface(colorScheme))
                        .focused($searchFocused)
                        .onChange(of: store.searchFocusTrigger) { _, _ in searchFocused = true }
                    if !store.unifiedSearch.isEmpty {
                        Button { store.unifiedSearch = "" } label: {
                            SolarIcon(name: .closeCircle, size: 14)
                                .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                        }.buttonStyle(.plain)
                    } else {
                        Button { store.showQuickSwitcher = true } label: {
                            Text("⌘K")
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
                        }.buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(
                    ObsidianTokens.surfaceContainer(colorScheme),
                    in: RoundedRectangle(cornerRadius: ObsidianTokens.Radius.regular, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: ObsidianTokens.Radius.regular, style: .continuous)
                        .strokeBorder(
                            searchFocused ? ObsidianTokens.primaryAccent(colorScheme) : ObsidianTokens.outlineVariant(colorScheme),
                            lineWidth: 1
                        )
                }

                // Segmented Filter Tabs (2 balanced tabs) + optional Zalo Category button
                HStack(spacing: 6) {
                    let unreadTitle = store.l10n.filterUnread(0)
                        .replacingOccurrences(of: " (0)", with: "")
                        .replacingOccurrences(of: " 0", with: "")
                    HStack(spacing: 2) {
                        obsidianTabButton(
                            title: store.l10n.filterAll,
                            badgeCount: nil,
                            isSelected: !store.unifiedUnreadOnly
                        ) {
                            store.unifiedUnreadOnly = false
                        }
                        obsidianTabButton(
                            title: unreadTitle,
                            badgeCount: store.totalUnreadCount,
                            isSelected: store.unifiedUnreadOnly
                        ) {
                            store.unifiedUnreadOnly = true
                        }
                    }
                    .padding(3)
                    .background(
                        ObsidianTokens.surfaceContainer(colorScheme),
                        in: RoundedRectangle(cornerRadius: ObsidianTokens.Radius.regular, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: ObsidianTokens.Radius.regular, style: .continuous)
                            .strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                    }

                    if let zalo = store.zaloSession, let adapter = store.zaloAdapter,
                       !adapter.connectedStores.isEmpty {
                        ZaloCategoryFilterButton(store: zalo, accounts: adapter.connectedAccountOptions,
                                                 accountSelection: $store.unifiedZaloAccountIDs)
                            .padding(.horizontal, 6)
                            .frame(height: 32)
                            .background(
                                ObsidianTokens.surfaceContainer(colorScheme),
                                in: RoundedRectangle(cornerRadius: ObsidianTokens.Radius.regular, style: .continuous)
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: ObsidianTokens.Radius.regular, style: .continuous)
                                    .strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 12)
            .padding(.bottom, 8)

            if store.unifiedConversations.isEmpty && store.isLoadingThreads {
                ThreadListSkeletonView(count: 9, isCompact: store.bubbleDensity == .compact)
            } else if store.unifiedConversations.isEmpty {
                VStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: ObsidianTokens.Radius.md, style: .continuous)
                            .fill(ObsidianTokens.surfaceContainer(colorScheme))
                            .overlay {
                                RoundedRectangle(cornerRadius: ObsidianTokens.Radius.md, style: .continuous)
                                    .strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                            }
                        SolarIcon(name: .chatRoundDots, size: 20)
                            .foregroundStyle(ObsidianTokens.outline(colorScheme))
                    }
                    .frame(width: 44, height: 44)
                    VStack(spacing: 4) {
                        Text(store.l10n.inbox.noConversations)
                            .font(.googleSans(size: 13.5, weight: .semibold))
                            .foregroundStyle(ObsidianTokens.onSurface(colorScheme))
                            .multilineTextAlignment(.center)
                        Text(store.l10n.isVietnamese
                             ? "Thử đổi bộ lọc hoặc đồng bộ lại các kênh."
                             : "Try changing the filter or syncing again.")
                            .font(.googleSans(size: 12))
                            .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                            .multilineTextAlignment(.center)
                    }
                    Button {
                        store.syncConnectedProviders()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 11.5, weight: .medium))
                            Text(store.l10n.isVietnamese ? "Đồng bộ lại" : "Sync again")
                        }
                    }
                    .buttonStyle(ObsidianSecondaryButtonStyle(height: 32, horizontalPadding: 14))
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                let isCompact = store.bubbleDensity == .compact
                let rows = buildUnifiedRows(isCompact: isCompact)
                let config = InboxTableRenderConfig(
                    routeKey: "unified",
                    isCompact: isCompact,
                    colorScheme: colorScheme,
                    liquidGlassEnabled: liquidGlassEnabled,
                    accentColor: store.accentTheme.color
                )
                let tableActions = makeUnifiedTableActions()
                NativeInboxTableView(
                    rows: rows,
                    config: config,
                    scrollMetrics: scrollMetrics,
                    restoredOffset: store.inboxScrollOffset(for: .unified),
                    actions: tableActions
                )
                .overlay(alignment: .trailing) {
                    CustomScrollbarOverlay(model: scrollMetrics)
                }
            }
        }
        .onChange(of: actionMenu.presentation != nil) { _, showing in
            if !showing { menuConversationID = nil }
        }
        .confirmationDialog(
            store.l10n.inbox.deleteConversationTitle,
            isPresented: Binding(get: { deletion != nil }, set: { if !$0 { deletion = nil } }),
            presenting: deletion
        ) { item in
            Button(store.l10n.common.delete, role: .destructive) { store.perform(.delete, on: item) }
            Button(store.l10n.common.cancel, role: .cancel) {}
        } message: { item in
            if item.id.account.provider == .instagram {
                Text(store.l10n.inbox.deleteInstagramGroupNote)
            }
        }
        .alert(store.l10n.inbox.blockConversationTitle, isPresented: Binding(
            get: { blocking != nil }, set: { if !$0 { blocking = nil } }
        )) {
            if let item = blocking {
                Button(store.l10n.common.confirm, role: .destructive) {
                    store.perform(.block(!store.isThreadBlockedLocally(item)), on: item)
                    blocking = nil
                }
            }
            Button(store.l10n.common.cancel, role: .cancel) { blocking = nil }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func obsidianTabButton(
        title: String,
        badgeCount: Int?,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.googleSans(size: 11.5, weight: .medium))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(isSelected ? ObsidianTokens.onSurface(colorScheme) : ObsidianTokens.onSurfaceVariant(colorScheme))
                if let badgeCount, badgeCount > 0 {
                    Text(badgeCount > 99 ? "99+" : "\(badgeCount)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced).monospacedDigit())
                        .foregroundStyle(ObsidianTokens.onPrimaryContainer)
                        .padding(.horizontal, 4.5)
                        .padding(.vertical, 1)
                        .background(ObsidianTokens.primaryContainer, in: Capsule())
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .frame(height: 26)
            .background(
                isSelected ? ObsidianTokens.surfaceHigh(colorScheme) : Color.clear,
                in: RoundedRectangle(cornerRadius: ObsidianTokens.Radius.sm, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: ObsidianTokens.Radius.sm, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func makeUnifiedTableActions() -> InboxTableActions {
        InboxTableActions(
            onSelectRow: { model in
                if let item = store.unifiedConversations.first(where: { $0.id.storageKey == model.stableID }) {
                    store.selectConversation(item)
                }
            },
            onSelectRemoteResult: { _ in },
            onOpenMenu: { model, point in
                if let item = store.unifiedConversations.first(where: { $0.id.storageKey == model.stableID }) {
                    showActions(for: item, at: point)
                }
            },
            onContextMenu: { model in
                guard let item = store.unifiedConversations.first(where: { $0.id.storageKey == model.stableID }) else { return nil }
                let menu = NSMenu()
                for act in actions(for: item) {
                    if act.startsSection { menu.addItem(.separator()) }
                    let mi = NSMenuItem(title: act.title, action: #selector(InboxMenuTarget.invoke(_:)), keyEquivalent: "")
                    mi.representedObject = InboxMenuActionBox(act.action)
                    mi.target = InboxMenuTarget.shared
                    menu.addItem(mi)
                }
                return menu
            },
            onLoadMore: {
                if store.hasMoreUnified && store.unifiedSearch.isEmpty && !store.unifiedUnreadOnly {
                    store.loadMoreUnified()
                }
            },
            onScrollOffsetChanged: { offset in
                store.rememberInboxScroll(offset, for: .unified)
            }
        )
    }

    private func buildUnifiedRows(isCompact: Bool) -> [InboxTableRow] {
        var rows: [InboxTableRow] = []
        let list = store.unifiedConversations
        rows.reserveCapacity(list.count + 1)
        for item in list {
            let provider = item.id.account.provider
            rows.append(.thread(InboxRowModel(
                stableID: item.id.storageKey,
                thread: item.conversation,
                accountAvatar: store.zaloAccountAvatar(for: item.id.account),
                isSelected: store.selectedConversationID == item.id,
                accentColor: store.accentTheme.color,
                selectionColor: provider.inboxThemeColor,
                isCompact: isCompact,
                tapToOpenText: store.l10n.tapToOpen,
                youLabel: store.l10n.selfBadgeLabel,
                photoLabel: store.l10n.chat.inboxMediaPhoto,
                fileLabel: store.l10n.chat.mediaFile,
                draftPreview: item.id == store.selectedConversationID ? nil : store.savedDraftText(for: item),
                draftStatusText: store.l10n.unsentDraftLabel,
                hasUncertainSend: false,
                uncertainSendHelp: "",
                isPinned: store.isPinned(item),
                isSelecting: false,
                isChecked: false,
                isMenuOpen: menuConversationID == item.id,
                provider: provider
            )))
        }
        if store.hasMoreUnified && store.unifiedSearch.isEmpty && !store.unifiedUnreadOnly {
            rows.append(.loadMoreUnifiedButton(store.l10n.inbox.loadMore))
        }
        return rows
    }

    private func showActions(for item: WorkspaceConversation, at point: CGPoint) {
        menuConversationID = item.id
        actionMenu.show(at: point, actions: actions(for: item), width: 236)
    }

    private func actions(for item: WorkspaceConversation) -> [AppMenuAction] {
        let l = store.l10n
        let thread = item.conversation
        let capabilities = store.capabilities(for: item.id.account.provider)
        let direct = store.isKnownDirectThread(item)
        var actions: [AppMenuAction] = []
        if thread.isUnread {
            actions.append(AppMenuAction(title: l.inbox.markAsRead, icon: .letter) {
                store.perform(.read, on: item)
            })
        }
        actions.append(AppMenuAction(title: thread.isMuted ? l.unmuteButton : l.muteButton, icon: thread.isMuted ? .bell : .bellOff) {
            store.perform(.mute(!thread.isMuted), on: item)
        })
        if direct {
            actions.append(AppMenuAction(title: l.inbox.viewProfile, icon: .userCircle) {
                store.perform(.profile, on: item)
            })
        }
        if capabilities.contains(.pinning) {
            let pinned = store.isPinned(item)
            actions.append(AppMenuAction(title: pinned ? l.inbox.unpinChat : l.inbox.pinChat, icon: .pin, startsSection: true) {
                store.setPinned(!pinned, on: item)
            })
        }
        if capabilities.contains(.conversationManagement) {
            actions.append(AppMenuAction(title: l.archiveThreadLabel, icon: .inboxArchive, startsSection: !direct) {
                store.perform(.archive, on: item)
            })
        }
        if capabilities.contains(.blocking), direct {
            let blocked = store.isThreadBlockedLocally(item)
            actions.append(AppMenuAction(title: blocked ? l.inbox.unblock : l.inbox.block, icon: .shield, startsSection: true) {
                if blocked { store.perform(.block(false), on: item) }
                else { blocking = item }
            })
        }
        if capabilities.contains(.deletion) {
            actions.append(AppMenuAction(title: l.inbox.deleteChat, icon: .trash, destructive: true) {
                deletion = item
            })
        }
        return actions
    }

}

private struct UnifiedChatHoverActions: ViewModifier {
    let isSelected: Bool
    let selectionColor: Color
    let isMenuOpen: Bool
    let onOpen: (CGPoint) -> Void
    @State private var hovering = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.liquidGlassEnabled) private var liquidGlassEnabled

    func body(content: Content) -> some View {
        content
            .overlay {
                InboxHoverActionsOverlay(
                    isVisible: hovering || isMenuOpen,
                    overlayColor: inboxHoverOverlayColor(
                        isSelected: isSelected, selectionColor: selectionColor,
                        liquidGlassEnabled: liquidGlassEnabled, colorScheme: colorScheme
                    ),
                    onOpen: onOpen
                )
            }
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
    }
}

private struct UnifiedNewChatButton: View {
    let store: WorkspaceStore
    @Environment(AppActionMenuController.self) private var menu
    @Environment(\.liquidGlassEnabled) private var liquidGlassEnabled
    @State private var anchor = CGRect.zero

    var body: some View {
        Button {
            let providers = store.connectedProviders
            if providers.count == 1, let provider = providers.first {
                store.openNewChat(for: provider)
            } else {
                let actions = providers.map { provider in
                    AppMenuAction(title: provider.title, icon: .penNewSquare) {
                        store.openNewChat(for: provider)
                    }
                }
                menu.show(at: CGPoint(x: anchor.minX, y: anchor.maxY + 5), actions: actions)
            }
        } label: {
            SolarIcon(name: .penNewSquare, size: 15)
        }
        .buttonStyle(ObsidianPrimaryIconButtonStyle(size: 32, cornerRadius: ObsidianTokens.Radius.regular))
        .help(store.l10n.newChat)
        .accessibilityLabel(store.l10n.newChat)
        .background {
            GeometryReader { geometry in
                let frame = geometry.frame(in: .global)
                Color.clear.onAppear { anchor = frame }.onChange(of: frame) { _, value in anchor = value }
            }.allowsHitTesting(false)
        }
    }
}
