import SwiftUI
import AppKit

struct MainSplitView: View {
    private static let panelAnimation: Animation = ObsidianTokens.Motion.panelTransition
    private static let headerHeight: CGFloat = ObsidianTokens.Layout.titleBarHeight

    @Bindable var store: WorkspaceStore
    @Binding var appearanceColorScheme: String
    @Binding var liquidGlassEnabled: Bool
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("messenger.navigationRailExpanded") private var isNavRailExpanded = false
    @State private var sidebarWidth: CGFloat = ObsidianTokens.Layout.defaultSidebarWidth
    @State private var sidebarDragStartWidth: CGFloat?
    @State private var isResizingSidebar = false
    @State private var isWindowLiveResizing = false
    @State private var frozenBubbleWidth: CGFloat?
    @State private var isHoveringResizeHandle = false
    @State private var isChatListCollapsed = false
    @State private var isPanelAnimating = false
    @State private var panelAnimationTask: Task<Void, Never>?
    @State private var emojiPickerThreadID: String?
    private struct ZaloProfileModalTarget {
        let threadID: String
        let fallbackName: String
        let api: ZaloAPI
    }

    @State private var nicknameEditorThreadID: String?
    @State private var nicknameMember: ThreadParticipant?
    @State private var zaloProfileTarget: ZaloProfileModalTarget?
    @State private var isSettingsPresented = false
    @State private var showConnectModal = false
    @State private var modalProvider: MessagingProviderID = .messenger
    @State private var modalMovingForward = true
    @State private var loginProvider: MessagingProviderID = .messenger
    @State private var loginMovingForward = true
    @State private var actionMenu = AppActionMenuController()
    @State private var reactionPicker = ReactionPickerController()

    @ViewBuilder
    private var zaloProfileOverlay: some View {
        if let target = zaloProfileTarget {
            ZStack {
                Color.black.opacity(0.46)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
                    .onTapGesture {
                        zaloProfileTarget = nil
                    }

                ZaloProfileView(
                    threadID: target.threadID,
                    fallbackName: target.fallbackName,
                    api: target.api,
                    onClose: { zaloProfileTarget = nil }
                )
                .accessibilityAddTraits(.isModal)
            }
            .onKeyPress(.escape) {
                zaloProfileTarget = nil
                return .handled
            }
            .transition(.opacity)
            .zIndex(18)
        }
    }

    private var isRootModalPresented: Bool {
        showConnectModal ||
        isSettingsPresented ||
        zaloProfileTarget != nil ||
        store.inspectingReactionsForMessage != nil ||
        store.showQuickSwitcher ||
        store.showNewChatSheet ||
        store.showRestoreSheet ||
        store.forwardingMessage != nil ||
        store.pendingUnsendMessage != nil
    }

    var body: some View {
        secondaryOverlayHost
            .errorToast(message: activeErrorToastMessage, onDismiss: clearErrorToastMessages)
            .onDisappear {
                panelAnimationTask?.cancel()
                panelAnimationTask = nil
            }
            .environment(actionMenu)
            .environment(reactionPicker)
    }

    private var configuredRoot: some View {
        rootContent
            .zaloFloatingCallHost(store: store)
            .modifier(ZaloAccountLoginPresenter(store: store))
            .onReceive(NotificationCenter.default.publisher(for: .zaloCallAgain)) { notification in
                guard store.activeProviderID == .zalo, let id = store.selectedThreadID else { return }
                store.zaloSession?.zaloCalls.dial(threadID: id, title: store.activeThread?.title ?? "Zalo",
                    avatar: store.activeThread?.avatarURL ?? "", video: notification.object as? Bool ?? false)
            }
            .task(id: "\(store.activeProviderID.rawValue):\(store.selectedThreadID ?? "")") {
                guard store.activeProviderID == .messenger, let threadID = store.selectedThreadID else { return }
                while !Task.isCancelled {
                    _ = try? await store.threadNicknames(threadID: threadID, refresh: true)
                    do { try await Task.sleep(for: .seconds(60)) } catch { return }
                }
            }
            .ignoresSafeArea(.container, edges: .top)
            .environment(\.conversationInteractionEnabled, !isRootModalPresented)
            .allowsHitTesting(!isRootModalPresented)
            .disabled(isRootModalPresented)
            .accessibilityHidden(isRootModalPresented)
            .onChange(of: isRootModalPresented, initial: true) { _, blocked in
                OverlayOcclusionRegistry.shared.setModalBlocked(blocked, id: "mainSplitView.modal")
            }
    }

    private var primaryOverlayHost: some View {
        configuredRoot
            .background { windowBackground }
            .overlay(alignment: .top) { headerOverlay }
            .overlay { connectModalOverlay }
            .modifier(ConnectModalStateObserver(store: store, selected: $modalProvider,
                                                movingForward: $modalMovingForward, isPresented: $showConnectModal))
            .overlay { reactionAndProfileOverlay }
            .overlay { settingsOverlay }
            .animation(ObsidianTokens.Motion.overlayTransition, value: isSettingsPresented)
            .toolbarBackground(.hidden, for: .windowToolbar)
            .animation(ObsidianTokens.Motion.panelTransition, value: store.authState == .ready)
    }

    private var secondaryOverlayHost: some View {
        primaryOverlayHost
            .overlay { quickSwitcherOverlay }
            .animation(ObsidianTokens.Motion.overlayTransition, value: store.showQuickSwitcher)
            .overlay { newChatOverlay }
            .animation(ObsidianTokens.Motion.overlayTransition, value: store.showNewChatSheet)
            .onChange(of: store.showNewChatSheet) { _, isShown in
                if !isShown {
                    store.finishNewChatSheetDismissal()
                }
            }
            .overlay { restoreSheetOverlay }
            .animation(ObsidianTokens.Motion.overlayTransition, value: store.showRestoreSheet)
            .overlay { forwardMessageOverlay }
            .overlay { unsendConfirmOverlay }
            .overlay { AppActionMenuLayer(controller: actionMenu) }
            .overlay { ReactionPickerLayer(controller: reactionPicker) }
    }

    @ViewBuilder
    private var rootContent: some View {
        ZStack {
            if !store.hasConnectedAccount {
                ProviderConnectCarousel(store: store, selected: $loginProvider, movingForward: $loginMovingForward)
                    .transition(.opacity)
            } else {
                authenticatedContent
            }
        }
    }

    private var authenticatedContent: some View {
        ZStack {
            GeometryReader { splitGeo in
                let isUnified = store.route == .unified
                let isZaloContacts = !isUnified && store.activeProviderID == .zalo && store.selectedFolder == .contacts
                let hasSelectedChat = store.selectedThreadID != nil || store.activeHeader != nil
                let showInfo = !isZaloContacts && store.showThreadInfo && hasSelectedChat
                let _ = AppFontManager.shared.activeFontID
                let activeHeaderTitle = isUnified
                    ? store.allInboxTitle
                    : store.l10n.folderTitle(store.selectedFolder)
                let hasCollapseButton = isUnified
                    ? (store.selectedConversationID != nil)
                    : (hasSelectedChat || isZaloContacts)
                let minSidebarWidth = SidebarLayoutMetrics.minimumWidth(
                    title: activeHeaderTitle,
                    showsChevron: !isUnified,
                    trailingButtonCount: hasCollapseButton ? 3 : 2
                )
                let targetRailWidth: CGFloat = 0
                let targetInfoWidth: CGFloat = showInfo ? ObsidianTokens.Layout.threadInfoWidth : 0
                let maxSidebarWidth = SidebarLayoutMetrics.maximumWidth(
                    availableWidth: splitGeo.size.width,
                    railWidth: targetRailWidth,
                    infoWidth: targetInfoWidth,
                    minWidth: minSidebarWidth
                )
                let effectiveSidebarWidth = min(maxSidebarWidth, max(minSidebarWidth, sidebarWidth))
                let targetSidebarWidth: CGFloat = isChatListCollapsed ? 0 : effectiveSidebarWidth
                let gap = ObsidianTokens.Layout.panelGap
                let totalGaps: CGFloat = gap * 2 + (isChatListCollapsed ? 0 : gap) + (showInfo ? gap : 0)
                let targetChatWidth = max(320, splitGeo.size.width - targetRailWidth - targetSidebarWidth - targetInfoWidth - totalGaps)
                let stabilizedMaxBubbleWidth = max(220, min(((targetChatWidth - 32) * 0.52 / 4).rounded() * 4, 560))

                splitLayout(
                    effectiveSidebarWidth: effectiveSidebarWidth,
                    minSidebarWidth: minSidebarWidth,
                    maxSidebarWidth: maxSidebarWidth,
                    stabilizedMaxBubbleWidth: stabilizedMaxBubbleWidth,
                    isZaloContacts: isZaloContacts,
                    showInfo: showInfo
                )
            }
        }
        .padding(.top, Self.headerHeight)
        .transition(.opacity)
    }

    private func splitLayout(
        effectiveSidebarWidth: CGFloat,
        minSidebarWidth: CGFloat,
        maxSidebarWidth: CGFloat,
        stabilizedMaxBubbleWidth: CGFloat,
        isZaloContacts: Bool,
        showInfo: Bool
    ) -> some View {
        let gap = ObsidianTokens.Layout.panelGap
        return HStack(spacing: 0) {
            sidebarPanel(
                effectiveSidebarWidth: effectiveSidebarWidth,
                minSidebarWidth: minSidebarWidth,
                maxSidebarWidth: maxSidebarWidth,
                stabilizedMaxBubbleWidth: stabilizedMaxBubbleWidth
            )

            if !isChatListCollapsed {
                Color.clear
                    .frame(width: gap, height: 1)
            }

            detailPanel(
                isZaloContacts: isZaloContacts,
                stabilizedMaxBubbleWidth: stabilizedMaxBubbleWidth
            )

            if showInfo {
                Color.clear
                    .frame(width: gap, height: 1)

                threadInfoPanel
            }
        }
        .padding(.horizontal, gap)
        .padding(.bottom, gap)
        .background {
            WindowLiveResizeObserver(
                onStart: {
                    if frozenBubbleWidth == nil {
                        frozenBubbleWidth = stabilizedMaxBubbleWidth
                    }
                    isWindowLiveResizing = true
                },
                onEnd: {
                    isWindowLiveResizing = false
                    if !isResizingSidebar {
                        frozenBubbleWidth = nil
                    }
                }
            )
            .frame(width: 0, height: 0)
        }
        .animation(Self.panelAnimation, value: isNavRailExpanded)
        .animation(Self.panelAnimation, value: isChatListCollapsed)
        .animation(Self.panelAnimation, value: store.showThreadInfo)
        .onChange(of: store.selectedThreadID) { _, _ in emojiPickerThreadID = nil; nicknameEditorThreadID = nil }
        .onChange(of: store.selectedConversationID) { _, _ in nicknameMember = nil; nicknameEditorThreadID = nil }
        .onChange(of: store.activeProviderID) { _, _ in emojiPickerThreadID = nil; nicknameEditorThreadID = nil }
        .onChange(of: store.selectedFolder) { _, _ in
            if isChatListCollapsed {
                animatePanelChange {
                    isChatListCollapsed = false
                }
            }
        }
        .onChange(of: store.selectedThreadID == nil && store.activeHeader == nil) { _, noSelection in
            if noSelection && isChatListCollapsed {
                animatePanelChange {
                    isChatListCollapsed = false
                }
            }
        }
    }

    private func sidebarPanel(
        effectiveSidebarWidth: CGFloat,
        minSidebarWidth: CGFloat,
        maxSidebarWidth: CGFloat,
        stabilizedMaxBubbleWidth: CGFloat
    ) -> some View {
        let panelShape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.lg, style: .continuous)
        return ZStack {
            VStack(spacing: 0) {
                if store.isE2EEPinChallengeActive {
                    HStack {
                        Button(store.l10n.inbox.restoreEncryptedHistory) { store.openRestoreMessagesSheet() }
                        Spacer()
                        Button { store.dismissE2EEPinChallenge() } label: { Image(systemName: "xmark") }
                    }
                    .font(.caption)
                    .padding(10)
                }
                if store.route == .unified {
                    UnifiedInboxView(store: store, onCollapseChatList: {
                        animatePanelChange { isChatListCollapsed = true }
                    })
                } else {
                    SidebarView(store: store, onCollapseChatList: {
                        animatePanelChange {
                            isChatListCollapsed = true
                        }
                    })
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .frame(width: effectiveSidebarWidth)
        .platformSwitchMotion(store.route, forward: store.headerMovingForward)
        .background(
            ObsidianTokens.surfaceLow(colorScheme).opacity(liquidGlassEnabled ? 0.90 : 1.0),
            in: panelShape
        )
        .clipShape(panelShape)
        .overlay {
            panelShape
                .strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .frame(width: isChatListCollapsed ? 0 : effectiveSidebarWidth, alignment: .leading)
        .opacity(isChatListCollapsed ? 0 : 1)
        .allowsHitTesting(!isChatListCollapsed)
        .overlay(alignment: .trailing) {
            if !isChatListCollapsed {
                sidebarResizeHandle(
                    minWidth: minSidebarWidth,
                    maxWidth: maxSidebarWidth,
                    currentEffectiveWidth: effectiveSidebarWidth,
                    currentBubbleWidth: stabilizedMaxBubbleWidth
                )
                .offset(x: 4)
                .zIndex(2)
            }
        }
    }

    private func detailPanel(
        isZaloContacts: Bool,
        stabilizedMaxBubbleWidth: CGFloat
    ) -> some View {
        let panelShape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.lg, style: .continuous)
        return ZStack {
            if isZaloContacts, let zalo = store.zaloSession {
                ZaloContactsDetailView(
                    store: zalo,
                    accent: store.accentTheme.color,
                    isChatListCollapsed: isChatListCollapsed,
                    onExpandChatList: {
                        animatePanelChange {
                            isChatListCollapsed = false
                        }
                    }
                )
                .platformSwitchMotion(store.activeProviderID, forward: store.providerMovingForward)
            } else if store.selectedThreadID != nil || store.activeHeader != nil {
                ChatView(
                    store: store,
                    isChatListCollapsed: isChatListCollapsed,
                    stabilizedMaxBubbleWidth: frozenBubbleWidth ?? stabilizedMaxBubbleWidth,
                    isPanelAnimating: isPanelAnimating || isResizingSidebar || isWindowLiveResizing,
                    onExpandChatList: {
                        animatePanelChange {
                            isChatListCollapsed = false
                        }
                    }
                )
                .id(store.selectedConversationID)
                .platformSwitchMotion(store.activeProviderID, forward: store.providerMovingForward)
            } else {
                emptyDetailState
            }

            if let threadID = emojiPickerThreadID,
               threadID == store.selectedThreadID, store.activeProviderID == .messenger {
                ChatEmojiPickerOverlay(store: store, threadID: threadID) {
                    emojiPickerThreadID = nil
                }
                .registerOverlayOcclusionFrame(id: "detail.emojiPicker")
                .zIndex(10)
            }

            if let threadID = nicknameEditorThreadID,
               threadID == store.selectedThreadID, store.activeProviderID == .messenger || store.activeProviderID == .zalo {
                ChatNicknameEditorOverlay(store: store, threadID: threadID, target: nicknameMember) {
                    nicknameEditorThreadID = nil
                }
                .registerOverlayOcclusionFrame(id: "detail.nicknameEditor")
                .zIndex(11)
            }

            if (store.selectedThreadID != nil || store.activeHeader != nil),
               store.previewImageURL != nil {
                PhotoViewerOverlay(store: store)
                    .registerOverlayOcclusionFrame(id: "detail.photoViewer")
                    .transition(.opacity)
                    .zIndex(5)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            ObsidianTokens.surface(colorScheme).opacity(liquidGlassEnabled ? 0.88 : 1.0),
            in: panelShape
        )
        .clipShape(panelShape)
        .overlay {
            panelShape
                .strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                .allowsHitTesting(false)
        }
    }

    private var threadInfoPanel: some View {
        let panelShape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.lg, style: .continuous)
        return ThreadInfoView(
            store: store,
            onCustomizeEmoji: { emojiPickerThreadID = store.selectedThreadID },
            onCustomizeNicknames: { member in
                nicknameMember = member
                nicknameEditorThreadID = store.selectedThreadID
            },
            onOpenZaloProfile: { threadID, fallbackName, api in
                zaloProfileTarget = ZaloProfileModalTarget(
                    threadID: threadID,
                    fallbackName: fallbackName,
                    api: api
                )
            }
        )
        .id(store.selectedConversationID)
        .frame(width: ObsidianTokens.Layout.threadInfoWidth)
        .overlay {
            if emojiPickerThreadID != nil || nicknameEditorThreadID != nil {
                Color.black.opacity(0.65).clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
        .allowsHitTesting(emojiPickerThreadID == nil && nicknameEditorThreadID == nil)
        .background(
            ObsidianTokens.surfaceLow(colorScheme).opacity(liquidGlassEnabled ? 0.90 : 1.0),
            in: panelShape
        )
        .clipShape(panelShape)
        .overlay {
            panelShape
                .strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .transition(.move(edge: .trailing).combined(with: .opacity))
    }

    /// Single shared Liquid Glass backdrop for the entire window — avoids 4x redundant blur passes!
    private var windowBackground: some View {
        ZStack {
            if liquidGlassEnabled {
                LiquidGlassBackground()
                    .ignoresSafeArea()
                    .transaction { $0.animation = nil }
            }
            ObsidianTokens.surfaceLowest(colorScheme)
                .opacity(liquidGlassEnabled ? 0.84 : 1.0)
                .ignoresSafeArea()
        }
    }

    @ViewBuilder
    private var headerOverlay: some View {
        if let provider = !store.hasConnectedAccount ? loginProvider : nil {
            HStack(spacing: 6) {
                ConnectProviderHeader(provider: provider, movingForward: loginMovingForward)
            }
            .frame(maxWidth: .infinity)
            .frame(height: Self.headerHeight)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea(.container, edges: .top)
            .allowsHitTesting(false)
        } else {
            WorkspaceTopBarView(
                store: store,
                isSettingsOpen: isSettingsPresented,
                onOpenSettings: {
                    isSettingsPresented.toggle()
                },
                onAddProvider: {
                    openConnectModal()
                }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    @ViewBuilder
    private var connectModalOverlay: some View {
        if showConnectModal {
            ConnectPlatformModal(store: store, selected: $modalProvider, movingForward: $modalMovingForward) {
                store.zaloAdapter?.closePendingLogin()
                withAnimation(.easeInOut(duration: 0.18)) { showConnectModal = false }
            }
            .transition(.opacity)
            .zIndex(30)
        }
    }

    private var reactionAndProfileOverlay: some View {
        ZStack {
            if let inspectingMessage = store.inspectingReactionsForMessage {
                ReactionDetailsModal(store: store, message: inspectingMessage)
                    .accessibilityAddTraits(.isModal)
                    .transition(.opacity)
                    .zIndex(15)
            }
            zaloProfileOverlay
        }
        .animation(.easeInOut(duration: 0.16), value: store.inspectingReactionsForMessage != nil)
        .animation(.easeInOut(duration: 0.16), value: zaloProfileTarget != nil)
    }

    @ViewBuilder
    private var settingsOverlay: some View {
        if isSettingsPresented {
            GeometryReader { geometry in
                ZStack {
                    Color.black.opacity(0.46)
                        .ignoresSafeArea()
                        .accessibilityHidden(true)
                        .onTapGesture {
                            isSettingsPresented = false
                        }

                    SettingsView(
                        store: store,
                        appearanceColorScheme: $appearanceColorScheme,
                        liquidGlassEnabled: $liquidGlassEnabled,
                        onClose: { isSettingsPresented = false },
                        size: CGSize(
                            width: min(900, geometry.size.width - 48),
                            height: min(620, geometry.size.height - 48)
                        )
                    )
                    .accessibilityAddTraits(.isModal)
                    .padding(24)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity)
            .zIndex(20)
        }
    }

    @ViewBuilder
    private var quickSwitcherOverlay: some View {
        if store.showQuickSwitcher {
            ZStack {
                Color.black.opacity(0.55)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
                    .onTapGesture {
                        store.showQuickSwitcher = false
                    }

                QuickSwitcherView(store: store)
                    .accessibilityAddTraits(.isModal)
            }
            .transition(.opacity)
            .zIndex(25)
        }
    }

    @ViewBuilder
    private var newChatOverlay: some View {
        if store.showNewChatSheet {
            ZStack {
                Color.black.opacity(0.42)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
                    .onTapGesture {
                        store.closeNewChat()
                    }

                NewChatSheet(store: store)
                    .frame(maxWidth: 460, maxHeight: 540)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: .black.opacity(0.32), radius: 22, y: 10)
                    .accessibilityAddTraits(.isModal)
            }
            .transition(.opacity)
            .zIndex(30)
        }
    }

    @ViewBuilder
    private var restoreSheetOverlay: some View {
        if store.showRestoreSheet {
            ZStack {
                Color.black.opacity(0.46)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
                    .onTapGesture {
                        store.showRestoreSheet = false
                    }

                store.restoreView()
                    .fixedSize()
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: .black.opacity(0.32), radius: 22, y: 10)
                    .accessibilityAddTraits(.isModal)
            }
            .transition(.opacity)
            .zIndex(35)
        }
    }

    @ViewBuilder
    private var forwardMessageOverlay: some View {
        if let message = store.forwardingMessage {
            ZStack {
                Color.black.opacity(0.42).ignoresSafeArea()
                    .accessibilityHidden(true)
                    .onTapGesture { store.forwardingMessage = nil }
                ForwardMessageView(store: store, message: message) { store.forwardingMessage = nil }
                    .accessibilityAddTraits(.isModal)
            }
        }
    }

    @ViewBuilder
    private var unsendConfirmOverlay: some View {
        if let message = store.pendingUnsendMessage {
            ZStack {
                Color.black.opacity(0.42).ignoresSafeArea()
                    .accessibilityHidden(true)
                    .onTapGesture { store.pendingUnsendMessage = nil }
                VStack(alignment: .leading, spacing: 14) {
                    Text(store.l10n.unsendConfirmTitle).font(.googleSans(size: 19, weight: .bold))
                    Text(store.l10n.unsendConfirmBody).foregroundStyle(.secondary)
                    HStack {
                        Spacer()
                        Button(store.l10n.cancel) { store.pendingUnsendMessage = nil }
                            .buttonStyle(.plain)
                            .keyboardShortcut(.cancelAction)
                        Button(store.l10n.unsend) {
                            store.pendingUnsendMessage = nil
                            store.unsendMessage(message)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.red)
                    }
                }
                .padding(20)
                .frame(width: 340)
                .liquidGlassSurface(cornerRadius: 14)
                .accessibilityAddTraits(.isModal)
            }
        }
    }

    private var activeErrorToastMessage: String? {
        store.fileSendErrorMessage ?? store.pollSendErrorMessage
    }

    private func clearErrorToastMessages() {
        store.fileSendErrorMessage = nil
        store.pollSendErrorMessage = nil
    }

    private func openConnectModal() {
        guard let first = store.availableProviders.first(where: { !store.connectedProviders.contains($0) })
                ?? store.availableProviders.first(where: { $0 == .zalo }) else { return }
        modalProvider = first
        modalMovingForward = true
        withAnimation(.easeInOut(duration: 0.18)) { showConnectModal = true }
    }

    private func animatePanelChange(_ mutation: () -> Void) {
        panelAnimationTask?.cancel()
        isPanelAnimating = true
        withAnimation(Self.panelAnimation) {
            mutation()
        }
        panelAnimationTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(320))
            guard !Task.isCancelled else { return }
            isPanelAnimating = false
        }
    }

    private func sidebarResizeHandle(
        minWidth: CGFloat,
        maxWidth: CGFloat,
        currentEffectiveWidth: CGFloat,
        currentBubbleWidth: CGFloat
    ) -> some View {
        ZStack {
            HorizontalResizeCursorRegion()
                .background(Color.clear)

            Capsule()
                .fill(Color.primary.opacity(isResizingSidebar ? 0.32 : (isHoveringResizeHandle ? 0.18 : 0)))
                .frame(width: 2.5, height: isResizingSidebar ? 44 : 32)
                .animation(.easeOut(duration: 0.14), value: isHoveringResizeHandle || isResizingSidebar)
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            isHoveringResizeHandle = hovering
        }
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .global)
                .onChanged { value in
                    if sidebarDragStartWidth == nil {
                        sidebarDragStartWidth = currentEffectiveWidth
                        frozenBubbleWidth = currentBubbleWidth
                        isResizingSidebar = true
                    }
                    let startWidth = sidebarDragStartWidth ?? currentEffectiveWidth
                    let clamped = min(maxWidth, max(minWidth, startWidth + value.translation.width))
                    var transaction = Transaction()
                    transaction.animation = nil
                    withTransaction(transaction) {
                        sidebarWidth = clamped
                    }
                }
                .onEnded { _ in
                    sidebarDragStartWidth = nil
                    isResizingSidebar = false
                    frozenBubbleWidth = nil
                }
        )
        .help(store.l10n.inbox.dragResizeSidebar)
        .accessibilityLabel(store.l10n.inbox.resizeSidebar)
        .frame(width: 8)
        .frame(maxHeight: .infinity)
    }

    private var emptyDetailState: some View {
        let isVietnamese = store.l10n.noThreadSelected.lowercased().contains("chưa")
        let subtitle = isVietnamese
            ? "Chọn một cuộc trò chuyện bên trái hoặc tìm nhanh tin nhắn từ mọi kênh."
            : "Pick a conversation on the left or quickly find messages across all channels."
        let searchLabel = isVietnamese ? "Tìm kiếm" : "Search"
        let newMessageLabel = isVietnamese ? "Tin nhắn mới" : "New message"
        let quickFindLabel = isVietnamese ? "Tìm nhanh" : "Quick find"
        let closeChatLabel = isVietnamese ? "Đóng chat" : "Close chat"

        return VStack(spacing: 0) {
            // Rounded-square Cobalt Icon Badge (matching Stitch EmptyState.html)
            ZStack {
                RoundedRectangle(cornerRadius: ObsidianTokens.Radius.lg, style: .continuous)
                    .fill(ObsidianTokens.primaryContainer)
                SolarIcon(name: .chatRoundDots, size: 24)
                    .foregroundStyle(ObsidianTokens.onPrimaryContainer)
                    .accessibilityHidden(true)
            }
            .frame(width: 52, height: 52)
            .padding(.bottom, 18)

            // Title & Subtitle
            Text(store.l10n.noThreadSelected)
                .font(.googleSans(size: 21, weight: .semibold))
                .foregroundStyle(ObsidianTokens.onSurface(colorScheme))
                .multilineTextAlignment(.center)
                .padding(.bottom, 6)

            Text(subtitle)
                .font(.googleSans(size: 13, weight: .regular))
                .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .frame(maxWidth: 320)
                .padding(.bottom, 22)

            // Action Buttons
            HStack(spacing: 10) {
                Button {
                    store.showQuickSwitcher = true
                } label: {
                    HStack(spacing: 7) {
                        SolarIcon(name: .magnifier, size: 14)
                            .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                        Text(searchLabel)
                        Text("⌘K")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(ObsidianTokens.outline(colorScheme))
                    }
                }
                .buttonStyle(ObsidianSecondaryButtonStyle(height: 36, horizontalPadding: 14))

                Button {
                    let providers = store.connectedProviders
                    if let first = providers.first {
                        store.openNewChat(for: first)
                    }
                } label: {
                    HStack(spacing: 7) {
                        SolarIcon(name: .penNewSquare, size: 14)
                        Text(newMessageLabel)
                    }
                }
                .buttonStyle(ObsidianPrimaryButtonStyle(height: 36, horizontalPadding: 16))
            }
            .padding(.bottom, 22)

            // Subtle Hairline + Inline Shortcut Hints (floating directly on canvas)
            Rectangle()
                .fill(ObsidianTokens.outlineVariant(colorScheme))
                .frame(width: 280, height: 1)
                .padding(.bottom, 14)

            HStack(spacing: 14) {
                emptyShortcutHint(key: "⌘K", label: quickFindLabel)
                Text("·")
                    .foregroundStyle(ObsidianTokens.outline(colorScheme))
                emptyShortcutHint(key: "Esc", label: closeChatLabel)
            }
        }
        .padding(24)
    }

    private func emptyShortcutHint(key: String, label: String) -> some View {
        HStack(spacing: 6) {
            Text(key)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    ObsidianTokens.surfaceContainer(colorScheme),
                    in: RoundedRectangle(cornerRadius: ObsidianTokens.Radius.sm, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: ObsidianTokens.Radius.sm, style: .continuous)
                        .strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                }
            Text(label)
                .font(.googleSans(size: 12, weight: .regular))
                .foregroundStyle(ObsidianTokens.outline(colorScheme))
        }
    }
}

private struct HorizontalResizeCursorRegion: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        HorizontalResizeCursorView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        let _ = OverlayOcclusionRegistry.shared.hasBlockingModal
        nsView.window?.invalidateCursorRects(for: nsView)
    }
}

private final class HorizontalResizeCursorView: NSView {
    override func resetCursorRects() {
        super.resetCursorRects()
        guard !OverlayOcclusionRegistry.shared.hasBlockingModal else { return }
        addCursorRect(bounds, cursor: .resizeLeftRight)
    }
}

private struct WindowLiveResizeObserver: NSViewRepresentable {
    let onStart: () -> Void
    let onEnd: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onStart: onStart, onEnd: onEnd)
    }

    func makeNSView(context: Context) -> ObserverView {
        let view = ObserverView()
        view.coordinator = context.coordinator
        return view
    }

    func updateNSView(_ nsView: ObserverView, context: Context) {
        context.coordinator.onStart = onStart
        context.coordinator.onEnd = onEnd
        context.coordinator.observe(window: nsView.window)
    }

    static func dismantleNSView(_ nsView: ObserverView, coordinator: Coordinator) {
        coordinator.stopObserving()
    }

    final class ObserverView: NSView {
        weak var coordinator: Coordinator?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            coordinator?.observe(window: window)
        }
    }

    final class Coordinator: @unchecked Sendable {
        var onStart: () -> Void
        var onEnd: () -> Void
        private weak var observedWindow: NSWindow?
        private var tokens: [NSObjectProtocol] = []

        init(onStart: @escaping () -> Void, onEnd: @escaping () -> Void) {
            self.onStart = onStart
            self.onEnd = onEnd
        }

        func observe(window: NSWindow?) {
            guard observedWindow !== window else { return }
            stopObserving()
            guard let window else { return }
            observedWindow = window
            let nc = NotificationCenter.default
            tokens.append(
                nc.addObserver(forName: NSWindow.willStartLiveResizeNotification, object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated {
                        self?.onStart()
                    }
                }
            )
            tokens.append(
                nc.addObserver(forName: NSWindow.didEndLiveResizeNotification, object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated {
                        self?.onEnd()
                    }
                }
            )
        }

        func stopObserving() {
            let nc = NotificationCenter.default
            for token in tokens {
                nc.removeObserver(token)
            }
            tokens.removeAll()
            observedWindow = nil
        }

        deinit {
            stopObserving()
        }
    }
}
