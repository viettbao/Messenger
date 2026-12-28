import SwiftUI

struct ThreadInfoView: View {
    @Bindable var store: WorkspaceStore
    @Environment(\.colorScheme) private var colorScheme
    var onCustomizeEmoji: () -> Void = {}
    var onCustomizeNicknames: (ThreadParticipant?) -> Void = { _ in }
    var onOpenZaloProfile: ((String, String, ZaloAPI) -> Void)? = nil
    @State private var library: SharedTab?
    @State private var showSearchPage = false
    @State private var zaloSubpage: ZaloToolPage?
    @State private var zaloProfileThread: String?
    @State private var showZaloBatchForward = false

    @State var expandedSections: Set<InfoSection> = []
    @State private var hoveredSection: InfoSection?
    @State private var selectedInfoTab: InfoTab = .overview
    @State private var copiedThreadID = false

    enum InfoTab: String, CaseIterable, Identifiable {
        case overview
        case members
        case files

        var id: String { rawValue }

        func title(_ l10n: L10n) -> String {
            switch self {
            case .overview: l10n.isVietnamese ? "Tổng quan" : "Overview"
            case .members: l10n.isVietnamese ? "Thành viên" : "Members"
            case .files: l10n.isVietnamese ? "Tệp" : "Files"
            }
        }
    }

    enum InfoSection: String, CaseIterable, Identifiable {
        case chatInfo
        case members
        case manage
        case mediaAndFiles
        case privacyAndSupport

        var id: String { rawValue }

        func title(_ l10n: L10n) -> String {
            switch self {
            case .chatInfo: l10n.infoChatSection
            case .members: l10n.membersSection
            case .manage: l10n.manageSection
            case .mediaAndFiles: l10n.mediaSection
            case .privacyAndSupport: l10n.privacySection
            }
        }
    }

    private static let rowIconSize: CGFloat = 16

    @State private var renameText: String = ""
    @State private var isRenaming = false
    @State private var memberToRemove: ThreadParticipant?

    /// Admin actions are only offered when Messenger has confirmed the
    /// current user is an admin of this group (is_admin reported via sync).
    private var canManageMembers: Bool {
        store.threadParticipants.first(where: { $0.isSelf })?.isAdmin == true
    }

    private var isPendingMessageRequest: Bool {
        store.activeThread?.folder == "pending"
    }

    private var accent: Color {
        store.accentTheme.color
    }

    private var title: String {
        store.activeHeader?.title ?? store.activeThread?.title ?? "Messenger"
    }

    private var avatarURL: String? {
        store.activeHeader?.avatarURL ?? store.activeThread?.avatarURL
    }

    private var isE2EE: Bool {
        store.activeHeader?.isE2EE ?? store.activeThread?.isE2EE ?? false
    }

    private var subtitleText: String {
        if let sub = store.activeHeader?.subtitle, !sub.isEmpty, sub != "End-to-end encrypted" {
            return sub
        }
        return store.activeThread?.isMuted == true ? store.l10n.mutedBadge : ""
    }

    var body: some View {
        ZStack {
            info.opacity((library == nil && !showSearchPage && zaloSubpage == nil) ? 1 : 0)
                .allowsHitTesting(library == nil && !showSearchPage && zaloSubpage == nil)
                .accessibilityHidden(library != nil || showSearchPage || zaloSubpage != nil)
            if let library {
                SharedLibrary(store: store, tab: library) { self.library = nil }
            } else if showSearchPage, let threadID = store.selectedThreadID {
                InThreadSearchView(store: store, threadID: threadID) {
                    showSearchPage = false
                    store.threadInfoSearchRequestID = nil
                }
            } else if let zaloSubpage, let threadID = store.selectedThreadID {
                ZaloInfoSubpage(store: store, threadID: threadID, page: zaloSubpage) {
                    self.zaloSubpage = nil
                }
            }
        }
        .sheet(isPresented: $showZaloBatchForward) {
            if let zalo = store.zaloSession, let threadID = store.selectedThreadID {
                ZaloBatchForwardView(store: zalo, threadID: threadID)
            }
        }
        .sheet(isPresented: Binding(get: { zaloProfileThread != nil }, set: { if !$0 { zaloProfileThread = nil } })) {
            if let threadID = zaloProfileThread, let api = store.zaloSession?.api {
                ZaloProfileView(threadID: threadID, fallbackName: title, api: api) {
                    zaloProfileThread = nil
                }
            }
        }
        .onAppear {
            if store.threadInfoSearchRequestID != nil {
                library = nil
                zaloSubpage = nil
                showSearchPage = true
            }
        }
        .onChange(of: store.threadInfoSearchRequestID) { _, newValue in
            if newValue != nil {
                library = nil
                zaloSubpage = nil
                showSearchPage = true
            }
        }
        .onChange(of: store.selectedThreadID) { _, _ in
            library = nil
            zaloSubpage = nil
            showSearchPage = false
            store.threadInfoSearchRequestID = nil
        }
    }

    private var availableInfoTabs: [InfoTab] {
        store.activeThreadIsGroup ? [.overview, .members, .files] : [.overview, .files]
    }

    private var memberCountDisplay: Int {
        max(store.activeThread?.memberCount ?? 0, store.threadParticipants.count)
    }

    private var info: some View {
        VStack(spacing: 0) {
            CustomScrollView {
                VStack(spacing: 16) {
                    // Top Profile Header with Provider Badge
                    VStack(spacing: 10) {
                        ConversationAvatarView(
                            urlString: avatarURL,
                            title: title,
                            members: store.activeThread?.avatarMembers,
                            size: 72,
                            memberCount: store.activeThread?.memberCount
                        )
                        .overlay {
                            Circle().strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                        }
                        .providerBadgeCutout(
                            provider: store.activeProviderID,
                            markSize: 20,
                            offset: CGSize(width: 24, height: 24),
                            gap: 2
                        )

                        VStack(spacing: 3) {
                            Text(title)
                                .font(.googleSans(size: 17, weight: .semibold))
                                .foregroundStyle(ObsidianTokens.onSurface(colorScheme))
                                .multilineTextAlignment(.center)
                                .lineLimit(2)

                            let subLine: String = {
                                if store.activeThreadIsGroup && memberCountDisplay > 0 {
                                    return "\(store.activeProviderID.title) · \(memberCountDisplay) " + (store.l10n.isVietnamese ? "thành viên" : "members")
                                }
                                if !subtitleText.isEmpty { return subtitleText }
                                return store.activeProviderID.title
                            }()
                            Text(subLine)
                                .font(.googleSans(size: 12, weight: .regular))
                                .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                        }

                        if isE2EE {
                            Label {
                                Text(store.l10n.e2eeBadge)
                            } icon: {
                                SolarIcon(name: .lock, size: 12)
                            }
                            .font(.googleSans(size: 10.5, weight: .medium))
                            .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3.5)
                            .background(ObsidianTokens.surfaceContainer(colorScheme), in: Capsule())
                            .overlay {
                                Capsule().strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                            }
                        }
                    }
                    .padding(.top, 20)

                    // 3 Quick Action Tiles (Copy / Mute / Search)
                    HStack(spacing: 8) {
                        if store.activeProviderID == .zalo, let threadID = store.selectedThreadID, threadID.hasPrefix("u-") {
                            quickActionButton(icon: .userCircle, label: store.l10n.threadInfo.zaloProfile) {
                                if let onOpenZaloProfile, let api = store.zaloSession?.api {
                                    onOpenZaloProfile(threadID, title, api)
                                } else {
                                    zaloProfileThread = threadID
                                }
                            }
                        } else if let href = store.activeHeader?.href,
                                  let url = store.conversationURL(for: href) {
                            quickActionButton(
                                icon: .link,
                                label: store.l10n.isVietnamese ? "Sao chép" : "Copy"
                            ) {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(url.absoluteString, forType: .string)
                            }
                        } else if let tid = store.selectedThreadID ?? store.activeHeader?.threadId {
                            quickActionButton(
                                icon: .link,
                                label: store.l10n.isVietnamese ? "Sao chép" : "Copy"
                            ) {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(tid, forType: .string)
                            }
                        }

                        quickActionButton(
                            icon: store.activeThread?.isMuted == true ? .bellOff : .bell,
                            label: store.activeThread?.isMuted == true ? store.l10n.unmuteButton : store.l10n.muteButton,
                            selected: store.activeThread?.isMuted == true
                        ) {
                            store.toggleMuteActiveThread()
                        }

                        quickActionButton(
                            icon: .magnifier,
                            label: store.l10n.search
                        ) {
                            library = nil
                            zaloSubpage = nil
                            showSearchPage = true
                            store.threadInfoSearchRequestID = UUID()
                        }
                    }
                    .padding(.horizontal, 14)

                    // Segmented Tab Bar (Tổng quan | Thành viên | Tệp)
                    HStack(spacing: 2) {
                        ForEach(availableInfoTabs) { tab in
                            let isSelected = selectedInfoTab == tab
                            Button {
                                withAnimation(ObsidianTokens.Motion.stateChange) {
                                    selectedInfoTab = tab
                                }
                            } label: {
                                Text(tab.title(store.l10n))
                                    .font(.googleSans(size: 11.5, weight: isSelected ? .semibold : .medium))
                                    .foregroundStyle(isSelected ? ObsidianTokens.onSurface(colorScheme) : ObsidianTokens.onSurfaceVariant(colorScheme))
                                    .lineLimit(1)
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
                    .padding(.horizontal, 14)

                    // Active Tab Content
                    Group {
                        switch selectedInfoTab {
                        case .overview:
                            overviewTabContent
                        case .members:
                            membersTabContent
                        case .files:
                            filesTabContent
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 16)
                }
            }

            // Bottom Pinned Footer (matching Stitch right sidebar design)
            infoFooter
        }
        .onChange(of: store.selectedThreadID) { _, _ in
            if selectedInfoTab == .members && !store.activeThreadIsGroup {
                selectedInfoTab = .overview
            }
            copiedThreadID = false
        }
    }

    private var overviewTabContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Grouped Action Card (# ID + Rename + Emoji + Archive + Zalo tools)
            let cardShape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.lg, style: .continuous)
            VStack(spacing: 0) {
                if let tid = store.selectedThreadID ?? store.activeHeader?.threadId {
                    HStack(spacing: 10) {
                        Text("#")
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundStyle(ObsidianTokens.outline(colorScheme))
                            .frame(width: 16)
                        Text(tid)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 6)
                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(tid, forType: .string)
                            copiedThreadID = true
                            Task { @MainActor in
                                try? await Task.sleep(for: .seconds(1.5))
                                copiedThreadID = false
                            }
                        } label: {
                            Image(systemName: copiedThreadID ? "checkmark" : "doc.on.doc")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(copiedThreadID ? ObsidianTokens.success : ObsidianTokens.outline(colorScheme))
                                .frame(width: 24, height: 24)
                        }
                        .buttonStyle(.plain)
                        .help(store.l10n.isVietnamese ? "Sao chép ID" : "Copy ID")
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                }

                if store.activeProviderID == .messenger && !store.activeThreadIsGroup {
                    infoCardDivider
                    infoCardRow(icon: .penNewSquare, title: store.l10n.threadInfo.editNicknames) {
                        onCustomizeNicknames(nil)
                    }
                } else if store.activeThreadIsGroup && store.capabilities.contains(.groupManagement) {
                    infoCardDivider
                    infoCardRow(icon: .penNewSquare, title: store.l10n.renameThreadLabel) {
                        renameText = title
                        isRenaming = true
                    }
                }

                if store.activeProviderID == .messenger {
                    infoCardDivider
                    infoCardRow(icon: .smileCircle, title: store.l10n.threadInfo.changeEmoji) {
                        onCustomizeEmoji()
                    }
                }

                if isPendingMessageRequest {
                    infoCardDivider
                    infoCardRow(icon: .inboxIn, title: store.l10n.acceptRequestLabel) {
                        store.acceptActiveMessageRequest()
                    }
                }

                if store.capabilities.contains(.conversationManagement) {
                    infoCardDivider
                    infoCardRow(icon: .inboxArchive, title: store.l10n.archiveThreadLabel) {
                        store.archiveActiveThread()
                    }
                }

                if store.activeProviderID == .zalo, store.selectedThreadID != nil {
                    if store.zaloSession != nil {
                        infoCardDivider
                        infoCardRow(icon: .pin, title: store.l10n.threadInfo.savedMessages) {
                            zaloSubpage = .savedMessages
                        }
                        infoCardDivider
                        infoCardRow(icon: .paintBrush, title: store.l10n.threadInfo.chatWallpaper) {
                            zaloSubpage = .wallpaper
                        }
                    }
                    if store.zaloSession?.api != nil {
                        infoCardDivider
                        infoCardRow(icon: .layersMinimalistic, title: store.l10n.threadInfo.conversationCategory) {
                            zaloSubpage = .category
                        }
                    }
                }
            }
            .background(ObsidianTokens.surfaceContainer(colorScheme), in: cardShape)
            .overlay {
                cardShape.strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
            }

            if let error = store.threadActionErrorMessage {
                Text(error)
                    .font(.googleSans(size: 11, weight: .medium))
                    .foregroundStyle(ObsidianTokens.error)
                    .lineLimit(3)
            }

            // Compact Members Preview Card (clicking switches to Members tab)
            if store.activeThreadIsGroup {
                let previewMembers = Array(store.threadParticipants.prefix(3))
                let extraCount = max(0, memberCountDisplay - 3)
                Button {
                    withAnimation(ObsidianTokens.Motion.stateChange) {
                        selectedInfoTab = .members
                    }
                } label: {
                    HStack(spacing: 10) {
                        HStack(spacing: -8) {
                            if previewMembers.isEmpty {
                                ForEach(0..<min(3, max(1, memberCountDisplay)), id: \.self) { _ in
                                    Circle()
                                        .fill(ObsidianTokens.surfaceHigh(colorScheme))
                                        .frame(width: 26, height: 26)
                                        .overlay(Circle().stroke(ObsidianTokens.surfaceContainer(colorScheme), lineWidth: 1.5))
                                }
                            } else {
                                ForEach(previewMembers) { p in
                                    CachedAvatarView(
                                        urlString: p.avatarURL.isEmpty ? nil : p.avatarURL,
                                        title: p.primaryName,
                                        size: 26
                                    )
                                    .overlay(Circle().stroke(ObsidianTokens.surfaceContainer(colorScheme), lineWidth: 1.5))
                                }
                            }
                            if extraCount > 0 {
                                Text("+\(extraCount)")
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(ObsidianTokens.onSurface(colorScheme))
                                    .frame(width: 26, height: 26)
                                    .background(ObsidianTokens.surfaceHigh(colorScheme), in: Circle())
                                    .overlay(Circle().stroke(ObsidianTokens.surfaceContainer(colorScheme), lineWidth: 1.5))
                            }
                        }

                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(store.l10n.isVietnamese ? "Thành viên" : "Members") (\(memberCountDisplay))")
                                .font(.googleSans(size: 12.5, weight: .semibold))
                                .foregroundStyle(ObsidianTokens.onSurface(colorScheme))
                            if let sub = store.activeHeader?.subtitle, !sub.isEmpty, sub != "End-to-end encrypted" {
                                Text(sub)
                                    .font(.googleSans(size: 11))
                                    .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                                    .lineLimit(1)
                            }
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(ObsidianTokens.outline(colorScheme))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(ObsidianTokens.surfaceContainer(colorScheme), in: cardShape)
                    .overlay {
                        cardShape.strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                    }
                    .contentShape(cardShape)
                }
                .buttonStyle(.plain)
            }

            // Shared Media Header + Shortcut
            HStack {
                Text(store.l10n.isVietnamese ? "Ảnh đã chia sẻ" : "Shared media")
                    .font(.googleSans(size: 12.5, weight: .semibold))
                    .foregroundStyle(ObsidianTokens.onSurface(colorScheme))
                Spacer()
                Button(store.l10n.isVietnamese ? "Xem tất cả" : "See all") {
                    zaloSubpage = nil
                    library = .media
                }
                .buttonStyle(.plain)
                .font(.googleSans(size: 11.5, weight: .medium))
                .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
            }
            .padding(.horizontal, 2)
            .padding(.top, 2)
        }
        .onAppear {
            if store.activeThreadIsGroup && store.threadParticipants.isEmpty {
                store.loadThreadParticipants()
            }
        }
    }

    private var membersTabContent: some View {
        let cardShape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.lg, style: .continuous)
        return VStack(alignment: .leading, spacing: 8) {
            membersSectionContent
        }
        .padding(8)
        .background(ObsidianTokens.surfaceContainer(colorScheme), in: cardShape)
        .overlay {
            cardShape.strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
        }
    }

    private var filesTabContent: some View {
        let cardShape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.lg, style: .continuous)
        return VStack(spacing: 0) {
            ForEach(Array(SharedTab.allCases.enumerated()), id: \.element) { idx, tab in
                if idx > 0 { infoCardDivider }
                infoCardRow(icon: tab.solarIcon, title: tab.rawValue) {
                    zaloSubpage = nil
                    library = tab
                }
            }
        }
        .background(ObsidianTokens.surfaceContainer(colorScheme), in: cardShape)
        .overlay {
            cardShape.strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
        }
    }

    private var infoFooter: some View {
        VStack(spacing: 2) {
            if store.activeProviderID == .messenger {
                footerActionRow(icon: .shieldLock, title: store.l10n.restoreEncrypted) {
                    store.openRestoreMessagesSheet()
                }
            }
            if store.activeProviderID == .zalo,
               let zalo = store.zaloSession,
               let threadID = store.selectedThreadID {
                let isHidden = zalo.hiddenThreadsUnlocked && zalo.hiddenZaloThreads.contains(where: { $0.id == threadID })
                footerActionRow(
                    icon: isHidden ? .eye : .eyeOff,
                    title: isHidden ? store.l10n.threadInfo.unhideChat : store.l10n.threadInfo.hideChatLocally
                ) {
                    let nextHidden = !zalo.hiddenZaloThreads.contains(where: { $0.id == threadID })
                    Task { await zalo.setThreadHidden(threadID, hidden: nextHidden) }
                }
            }
            footerActionRow(icon: .refresh, title: store.l10n.resyncChat) {
                store.forceSync()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(ObsidianTokens.outlineVariant(colorScheme))
                .frame(height: 1)
        }
    }

    private var infoCardDivider: some View {
        Rectangle()
            .fill(ObsidianTokens.outlineVariant(colorScheme))
            .frame(height: 1)
    }

    private func infoCardRow(icon: SolarIconName, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                SolarIcon(name: icon, size: 15)
                    .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                    .frame(width: 18)
                Text(title)
                    .font(.googleSans(size: 12.5, weight: .medium))
                    .foregroundStyle(ObsidianTokens.onSurface(colorScheme))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(ObsidianTokens.outline(colorScheme))
            }
            .padding(.horizontal, 12)
            .frame(height: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func footerActionRow(icon: SolarIconName, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                SolarIcon(name: icon, size: 15)
                    .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                    .frame(width: 18)
                Text(title)
                    .font(.googleSans(size: 12.5, weight: .medium))
                    .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .frame(height: 34)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func quickActionButton(icon: SolarIconName, label: String, selected: Bool = false, action: @escaping () -> Void) -> some View {
        ThreadInfoQuickActionTile(icon: icon, label: label, selected: selected, action: action)
    }

    private func accordionSection(_ section: InfoSection) -> some View {
        let isExpanded = expandedSections.contains(section)
        let shape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.regular, style: .continuous)
        return VStack(alignment: .leading, spacing: 2) {
            Button {
                withAnimation(ObsidianTokens.Motion.overlayTransition) {
                    if isExpanded {
                        expandedSections.remove(section)
                    } else {
                        expandedSections.insert(section)
                    }
                }
            } label: {
                HStack {
                    Text(section.title(store.l10n))
                        .font(.googleSans(size: 13, weight: .semibold))
                        .foregroundStyle(ObsidianTokens.onSurface(colorScheme))
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        .foregroundStyle(ObsidianTokens.outline(colorScheme))
                }
                .padding(.horizontal, 10)
                .frame(height: 38)
                .background {
                    shape.fill(hoveredSection == section ? ObsidianTokens.surfaceContainer(colorScheme) : Color.clear)
                }
                .contentShape(shape)
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                if hovering { hoveredSection = section }
                else if hoveredSection == section { hoveredSection = nil }
            }
            .animation(ObsidianTokens.Motion.stateChange, value: hoveredSection == section)
            .zIndex(1)

            if isExpanded {
                sectionContent(section)
                    .transition(.opacity)
                    .zIndex(0)
            }
        }
    }

    @ViewBuilder
    private func sectionContent(_ section: InfoSection) -> some View {
        switch section {
        case .chatInfo:
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 10) {
                    SolarIcon(name: isE2EE ? .shieldLock : .chatRound, size: Self.rowIconSize)
                        .foregroundStyle(accent)
                    Text(isE2EE ? "Đoạn chat được mã hóa đầu cuối" : store.activeProviderTitle)
                        .font(.googleSans(size: 12, weight: .regular))
                        .foregroundStyle(.secondary)
                }
                .modifier(InfoRow())
                if let tid = store.selectedThreadID ?? store.activeHeader?.threadId {
                    Text("ID: \(tid)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.tertiary).modifier(InfoRow())
                }
                if store.activeProviderID == .zalo, store.selectedThreadID != nil {
                    if store.zaloSession != nil {
                        zaloToolRow(icon: .pin, title: store.l10n.threadInfo.savedMessages) {
                            zaloSubpage = .savedMessages
                        }
                    }
                    if store.zaloSession?.api != nil {
                        zaloToolRow(icon: .layersMinimalistic, title: store.l10n.threadInfo.conversationCategory) {
                            zaloSubpage = .category
                        }
                    }
                }
            }

        case .mediaAndFiles:
            VStack(spacing: 2) {
                ForEach(SharedTab.allCases, id: \.self) { tab in
                    Button {
                        zaloSubpage = nil
                        library = tab
                    } label: {
                        HStack(spacing: 10) {
                            SolarIcon(name: tab.solarIcon, size: Self.rowIconSize)
                            Text(tab.rawValue)
                        }
                        .font(.googleSans(size: 13, weight: .medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }.buttonStyle(InfoButtonStyle())
                }
            }

        case .members:
            membersSectionContent

        case .manage:
            VStack(alignment: .leading, spacing: 2) {
                if store.activeProviderID == .whatsapp,
                   let wa = store.session as? WhatsAppStore,
                   let threadID = store.selectedThreadID {
                    WhatsAppDisappearingTimerPicker(
                        title: store.l10n.whatsapp.disappearingMessages,
                        seconds: wa.activeEphemeralSeconds
                    ) { next in
                        Task { await wa.updateDisappearingTimer(threadId: threadID, seconds: next) }
                    }
                    .padding(.leading, 18)
                    .padding(.trailing, 10)
                    .padding(.vertical, 8)

                    if store.activeThreadIsGroup {
                        WhatsAppGroupSafetyView(store: wa, groupId: threadID)
                    }
                }
                if store.activeProviderID == .zalo, store.selectedThreadID != nil {
                    if store.zaloSession != nil {
                        zaloToolRow(icon: .paintBrush, title: store.l10n.threadInfo.chatWallpaper) {
                            zaloSubpage = .wallpaper
                        }
                        zaloToolRow(icon: .arrowToTopRight, title: store.l10n.threadInfo.batchForward) {
                            showZaloBatchForward = true
                        }
                    }
                    if store.zaloSession?.api != nil {
                        zaloToolRow(icon: .letter, title: store.l10n.threadInfo.scheduledMessages) {
                            zaloSubpage = .scheduledMessages
                        }
                        zaloToolRow(icon: .bell, title: store.l10n.threadInfo.reminders) {
                            zaloSubpage = .reminders
                        }
                        zaloToolRow(icon: .checkCircle, title: store.l10n.threadInfo.localReminders) {
                            zaloSubpage = .localReminders
                        }
                    }
                }
                if store.activeProviderID == .messenger {
                    Button(action: onCustomizeEmoji) {
                        HStack(spacing: 10) {
                            SolarIcon(name: .smileCircle, size: Self.rowIconSize)
                            Text(store.l10n.threadInfo.changeEmoji)
                                .font(.googleSans(size: 12, weight: .medium))
                        }
                        .foregroundStyle(.secondary)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(InfoButtonStyle())
                }
                if store.activeProviderID == .messenger && !store.activeThreadIsGroup {
                    Button { onCustomizeNicknames(nil) } label: {
                        HStack(spacing: 10) {
                            SolarIcon(name: .penNewSquare, size: Self.rowIconSize)
                            Text(store.l10n.threadInfo.editNicknames)
                                .font(.googleSans(size: 12, weight: .medium))
                        }
                        .foregroundStyle(accent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(InfoButtonStyle())
                }
                if store.activeThreadIsGroup {
                    if isRenaming {
                        HStack(spacing: 6) {
                            TextField(store.l10n.renameThreadLabel, text: $renameText)
                                .textFieldStyle(.roundedBorder)
                                .font(.googleSans(size: 12))
                            Button(store.l10n.saveLabel) {
                                store.renameActiveThread(renameText)
                                isRenaming = false
                            }
                            .font(.googleSans(size: 12, weight: .semibold))
                            .buttonStyle(.plain)
                            .foregroundStyle(accent)
                            .disabled(renameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.isThreadActionRunning)
                        }
                    } else {
                        Button {
                            renameText = title
                            isRenaming = true
                        } label: {
                            HStack(spacing: 10) {
                                SolarIcon(name: .penNewSquare, size: Self.rowIconSize)
                                Text(store.l10n.renameThreadLabel)
                                    .font(.googleSans(size: 12, weight: .medium))
                            }
                            .foregroundStyle(accent)
                        }
                        .buttonStyle(InfoButtonStyle())
                    }
                }
                if isPendingMessageRequest {
                    Button {
                        store.acceptActiveMessageRequest()
                    } label: {
                        HStack(spacing: 10) {
                            SolarIcon(name: .inboxIn, size: Self.rowIconSize)
                            Text(store.l10n.acceptRequestLabel)
                                .font(.googleSans(size: 12, weight: .medium))
                        }
                        .foregroundStyle(accent)
                    }
                    .buttonStyle(InfoButtonStyle())
                    .disabled(store.isThreadActionRunning)
                }
                if store.capabilities.contains(.conversationManagement) {
                Button {
                    store.archiveActiveThread()
                } label: {
                    HStack(spacing: 10) {
                        SolarIcon(name: .inboxArchive, size: Self.rowIconSize)
                        Text(store.l10n.archiveThreadLabel)
                            .font(.googleSans(size: 12, weight: .medium))
                    }
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(InfoButtonStyle())
                .disabled(store.isThreadActionRunning)
                }

                if let error = store.threadActionErrorMessage {
                    Text(error)
                        .font(.googleSans(size: 11, weight: .medium))
                        .foregroundStyle(.red)
                        .lineLimit(3)
                }
            }

        case .privacyAndSupport:
            VStack(alignment: .leading, spacing: 2) {
                if store.activeProviderID == .messenger {
                    Button {
                        store.openRestoreMessagesSheet()
                    } label: {
                        HStack(spacing: 10) {
                            SolarIcon(name: .shieldLock, size: Self.rowIconSize)
                            Text(store.l10n.restoreEncrypted)
                                .font(.googleSans(size: 12, weight: .medium))
                        }
                        .foregroundStyle(accent)
                    }
                    .buttonStyle(InfoButtonStyle())
                }

                if store.activeProviderID == .zalo,
                   let zalo = store.zaloSession,
                   let threadID = store.selectedThreadID {
                    let isHidden = zalo.hiddenThreadsUnlocked && zalo.hiddenZaloThreads.contains(where: { $0.id == threadID })
                    zaloToolRow(
                        icon: isHidden ? .eye : .eyeOff,
                        title: isHidden
                            ? store.l10n.threadInfo.unhideChat
                            : store.l10n.threadInfo.hideChatLocally
                    ) {
                        let nextHidden = !zalo.hiddenZaloThreads.contains(where: { $0.id == threadID })
                        Task { await zalo.setThreadHidden(threadID, hidden: nextHidden) }
                    }
                }

                Button {
                    store.forceSync()
                } label: {
                    HStack(spacing: 10) {
                        SolarIcon(name: .refresh, size: Self.rowIconSize)
                        Text(store.l10n.resyncChat)
                            .font(.googleSans(size: 12, weight: .medium))
                    }
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(InfoButtonStyle())
            }
        }
    }

    // MARK: - Members (group threads)

    private var membersSectionContent: some View {
        VStack(alignment: .leading, spacing: 2) {
            if store.isThreadParticipantsLoading && store.threadParticipants.isEmpty {
                ProgressView()
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if store.threadParticipants.isEmpty && !store.isThreadParticipantsLoading && store.participantActionErrorMessage == nil {
                Text(store.l10n.noMembersLabel)
                    .font(.googleSans(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            ForEach(store.threadParticipants) { participant in
                HStack(spacing: 8) {
                    CachedAvatarView(
                        urlString: participant.avatarURL.isEmpty ? nil : participant.avatarURL,
                        title: participant.primaryName,
                        size: 36
                    )
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 3) {
                            Text(participant.primaryName).font(.googleSans(size: 12, weight: .medium)).lineLimit(1)
                            if participant.isSelf { memberBadge(store.l10n.selfBadgeLabel).fixedSize() }
                            if participant.isAdmin == true { memberBadge(store.l10n.adminBadgeLabel).fixedSize() }
                        }
                        if !participant.nickname.isEmpty && participant.nickname != participant.primaryName {
                            Text(participant.nickname).font(.googleSans(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }.help(participant.primaryName)
                    Spacer(minLength: 0)
                    if canManageMembers && !participant.isSelf {
                        Menu {
                            Button(participant.isAdmin == true ? store.l10n.demoteAdminLabel : store.l10n.promoteAdminLabel) {
                                store.updateThreadParticipantAdmin(participant.contactID, isAdmin: participant.isAdmin != true)
                            }
                            Button(store.l10n.removeMemberLabel, role: .destructive) { memberToRemove = participant }
                        } label: { SolarIcon(name: .menuDots, size: Self.rowIconSize).foregroundStyle(.secondary) }
                        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                        .disabled(store.isThreadActionRunning)
                    }
                    if canEdit(participant) {
                        Button { onCustomizeNicknames(participant) } label: {
                            SolarIcon(name: .penNewSquare, size: Self.rowIconSize).foregroundStyle(accent).frame(width: 28,height: 36).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(store.activeProviderID == .zalo ? store.l10n.threadInfo.editContactAlias : store.l10n.threadInfo.editNickname)
                    }
                }.modifier(InfoRow())
            }

            if store.threadParticipants.first?.partial == true {
                Text(store.l10n.threadInfo.partialMembers).font(.caption).foregroundStyle(.secondary)
            }
            if store.activeProviderID == .zalo,
               store.zaloSession?.api != nil, store.selectedThreadID != nil {
                zaloToolRow(icon: .link, title: store.l10n.threadInfo.zaloGroupTools) {
                    zaloSubpage = .groupTools
                }
            }
            if let error = store.participantActionErrorMessage {
                Text(error)
                    .font(.googleSans(size: 11, weight: .medium))
                    .foregroundStyle(.red)
                    .lineLimit(3)
            }
        }
        .onAppear {
            store.loadThreadParticipants()
        }
        .confirmationDialog(
            store.l10n.removeMemberConfirmTitle,
            isPresented: Binding(get: { memberToRemove != nil }, set: { if !$0 { memberToRemove = nil } }),
            titleVisibility: .visible
        ) {
            if let target = memberToRemove {
                Button(String(format: store.l10n.removeMemberConfirmMessage, target.displayName), role: .destructive) {
                    store.removeThreadParticipant(target.contactID)
                    memberToRemove = nil
                }
                Button(store.l10n.cancel, role: .cancel) {
                    memberToRemove = nil
                }
            }
        }
    }

    private func canEdit(_ member: ThreadParticipant) -> Bool {
        guard store.recoveryState == .online else { return false }
        switch store.activeProviderID {
        case .messenger:
            return !isE2EE && store.historyConnectionStatus == "connected" &&
                store.threadParticipants.count > 1 && store.threadParticipants.contains(where: { $0.isSelf })
        case .zalo: return member.canEditNickname == true && !member.isSelf
        case .instagram, .telegram, .whatsapp: return false
        }
    }

    private func zaloToolRow(icon: SolarIconName, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                SolarIcon(name: icon, size: Self.rowIconSize)
                Text(title)
                    .font(.googleSans(size: 12.5, weight: .medium))
            }
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(InfoButtonStyle())
    }

    private func memberBadge(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
            .padding(.horizontal, 6)
            .padding(.vertical, 1.5)
            .background(ObsidianTokens.surfaceHigh(colorScheme), in: Capsule())
            .overlay {
                Capsule().strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
            }
            .foregroundStyle(ObsidianTokens.primaryAccent(colorScheme))
    }
}

private struct ThreadInfoQuickActionTile: View {
    let icon: SolarIconName
    let label: String
    let selected: Bool
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.md, style: .continuous)
        return Button(action: action) {
            VStack(spacing: 5) {
                SolarIcon(name: icon, size: 16)
                    .foregroundStyle(
                        selected
                            ? ObsidianTokens.primaryAccent(colorScheme)
                            : (isHovered ? ObsidianTokens.onSurface(colorScheme) : ObsidianTokens.onSurfaceVariant(colorScheme))
                    )
                Text(label)
                    .font(.googleSans(size: 11, weight: .medium))
                    .foregroundStyle(
                        selected
                            ? ObsidianTokens.primaryAccent(colorScheme)
                            : (isHovered ? ObsidianTokens.onSurface(colorScheme) : ObsidianTokens.onSurfaceVariant(colorScheme))
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }
            .padding(.vertical, 9)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .background(
                selected || isHovered
                    ? ObsidianTokens.surfaceHigh(colorScheme)
                    : ObsidianTokens.surfaceContainer(colorScheme),
                in: shape
            )
            .overlay {
                shape.strokeBorder(
                    selected
                        ? ObsidianTokens.primaryAccent(colorScheme).opacity(0.55)
                        : ObsidianTokens.outlineVariant(colorScheme),
                    lineWidth: 1
                )
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(ObsidianTokens.Motion.stateChange, value: isHovered)
    }
}

private struct InfoRow: ViewModifier {
    @State private var hovered = false
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.regular, style: .continuous)
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 14)
            .padding(.trailing, 10)
            .frame(height: 38)
            .background(
                hovered ? ObsidianTokens.surfaceContainer(colorScheme) : Color.clear,
                in: shape
            )
            .contentShape(shape)
            .onHover { hovered = $0 }
            .animation(ObsidianTokens.Motion.stateChange, value: hovered)
    }
}

private struct InfoButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(InfoRow())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
