import SwiftUI

struct NavigationRailView: View {
    @Environment(AppUpdateController.self) private var updates
    @Bindable var store: WorkspaceStore
    @Binding var isExpanded: Bool
    let onToggleExpand: () -> Void
    let onOpenSettings: () -> Void
    var onAddProvider: () -> Void = {}
    @State private var profileAnchor = CGRect.zero
    @State private var isProfileMenuPresented = false
    @State private var signOutError: String?
    @State private var pendingZaloSignOut: (slot: String, name: String)?
    @Environment(AppActionMenuController.self) private var actionMenu
    @State private var profileSkeletonTimedOut = false
    @State private var hoveredRoute: WorkspaceRoute?
    @State private var draggingProvider: MessagingProviderID?
    @State private var dragStartIndex: Int?
    @State private var dragStartY: CGFloat = 0
    @State private var dragCurrentY: CGFloat = 0
    @State private var suppressNextTap = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.liquidGlassEnabled) private var liquidGlassEnabled
    @Environment(\.colorScheme) private var colorScheme

    private let selectionBlue = ObsidianTokens.primaryContainer
    private let selectionAnimation = ObsidianTokens.Motion.panelTransition
    private let reorderSwapAnimation = Animation.timingCurve(0.2, 0, 0, 1, duration: 0.22)
    private let reorderDropAnimation = Animation.timingCurve(0.2, 0, 0, 1, duration: 0.16)
    private let rowPitch: CGFloat = 52
    private let badgeTextYOffset: CGFloat = -0.5
    private var navigationRoutes: [WorkspaceRoute] { [.unified] + store.connectedProviders.map { .provider($0) } }
    private var selectionPosition: CGFloat { CGFloat(navigationRoutes.firstIndex(of: store.route) ?? 0) }
    private var railWidth: CGFloat {
        isExpanded ? ObsidianTokens.Layout.railExpandedWidth : ObsidianTokens.Layout.railCollapsedWidth
    }
    private var profileName: String {
        guard let name = store.profile?.name, !name.isEmpty else { return "Messenger" }
        return name
    }
    private var secondaryProfileLine: String? {
        if let nickname = store.profile?.nickname, !nickname.isEmpty {
            return nickname
        }
        if let username = store.profile?.username, !username.isEmpty {
            return username
        }
        return nil
    }

    /// Flat cobalt selection fill matching Stitch Obsidian Precision.
    private var selectionFill: Color {
        selectionColor(for: store.route)
    }

    var body: some View {
        VStack(spacing: 10) {
            navigationItems
            if !ConnectPlatformOptions.available(store.availableProviders, connected: store.connectedProviders).isEmpty {
                Rectangle()
                    .fill(ObsidianTokens.outlineVariant(colorScheme))
                    .frame(width: isExpanded ? nil : 28, height: 1)
                    .padding(.horizontal, isExpanded ? 10 : 0)
                    .padding(.vertical, 2)

                Button(action: onAddProvider) {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                        .frame(width: isExpanded ? nil : 44, height: 44)
                        .frame(maxWidth: isExpanded ? .infinity : nil)
                        .background(
                            RoundedRectangle(cornerRadius: ObsidianTokens.Radius.lg, style: .continuous)
                                .strokeBorder(
                                    ObsidianTokens.outlineVariant(colorScheme),
                                    style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                                )
                        )
                        .contentShape(RoundedRectangle(cornerRadius: ObsidianTokens.Radius.lg, style: .continuous))
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, alignment: .center)
                .help(store.l10n.inbox.addPlatform)
                .accessibilityLabel(store.l10n.inbox.addPlatform)
            }
            Spacer(minLength: 12)

            if !isExpanded { updateButton }
            footer
        }
        .padding(.horizontal, isExpanded ? 10 : 8)
        .padding(.top, 16)
        .padding(.bottom, 16)
        .frame(width: railWidth)
        .frame(maxHeight: .infinity)
        .alert(store.l10n.inbox.unableToSignOut, isPresented: Binding(
            get: { signOutError != nil }, set: { if !$0 { signOutError = nil } }
        )) {
            Button(store.l10n.close) { signOutError = nil }
        } message: {
            Text(signOutError ?? "")
        }
        .alert(
            store.l10n.inbox.signOutZaloTitle,
            isPresented: Binding(
                get: { pendingZaloSignOut != nil },
                set: { if !$0 { pendingZaloSignOut = nil } }
            )
        ) {
            Button(store.l10n.common.cancel, role: .cancel) {
                pendingZaloSignOut = nil
            }
            Button(store.l10n.signOut, role: .destructive) {
                guard let target = pendingZaloSignOut, let adapter = store.zaloAdapter else { return }
                pendingZaloSignOut = nil
                Task {
                    do { try await adapter.signOut(slot: target.slot, wipeLocalData: true) }
                    catch { signOutError = error.localizedDescription }
                }
            }
        } message: {
            let name = pendingZaloSignOut?.name ?? "Zalo"
            Text(store.l10n.inbox.signOutZaloMessage(name))
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            store.lockZaloHiddenThreads()
        }
        .task(id: store.authState == .ready && store.profile == nil) {
            guard store.authState == .ready && store.profile == nil else {
                profileSkeletonTimedOut = false
                return
            }
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            profileSkeletonTimedOut = true
        }
    }

    private var navigationItems: some View {
        let isReordering = draggingProvider != nil
        return ZStack(alignment: .top) {
            RailSelectionShape(position: selectionPosition, movingDown: store.headerMovingForward,
                               rowCount: navigationRoutes.count)
                .fill(selectionFill)
                .opacity(isReordering ? 0 : 1)
                .animation(reduceMotion ? nil : selectionAnimation, value: store.route)
                .animation(reduceMotion ? nil : reorderSwapAnimation, value: selectionPosition)
                .allowsHitTesting(false)

            VStack(spacing: 8) {
                workspaceButton(title: store.allInboxTitle, icon: .inboxIn, route: .unified)
                ForEach(store.connectedProviders) { provider in
                    let isDragging = draggingProvider == provider
                    workspaceButton(title: provider.title, icon: .chatRound, route: .provider(provider), isDragging: isDragging)
                        .scaleEffect(isDragging ? 1.04 : 1.0)
                        .shadow(color: Color.black.opacity(isDragging ? 0.24 : 0), radius: 10, y: 5)
                        .offset(y: dragOffsetY(for: provider))
                        .zIndex(isDragging ? 10 : (store.route == .provider(provider) ? 1 : 0))
                        .animation(reduceMotion ? nil : .spring(duration: 0.22, bounce: 0.12), value: isDragging)
                        .simultaneousGesture(reorderGesture(for: provider))
                }
            }
        }
        .coordinateSpace(name: "navigationRail")
        .frame(height: CGFloat(navigationRoutes.count) * rowPitch - 8)
    }

    private func dragOffsetY(for provider: MessagingProviderID) -> CGFloat {
        guard draggingProvider == provider,
              let startIndex = dragStartIndex,
              let currentIndex = store.connectedProviders.firstIndex(of: provider) else {
            return 0
        }
        let totalDelta = dragCurrentY - dragStartY
        let rawOffset = totalDelta - CGFloat(currentIndex - startIndex) * rowPitch
        let minOffset = -CGFloat(currentIndex) * rowPitch
        let maxOffset = CGFloat(max(0, store.connectedProviders.count - 1 - currentIndex)) * rowPitch
        return min(max(rawOffset, minOffset), maxOffset)
    }

    private func reorderGesture(for provider: MessagingProviderID) -> some Gesture {
        LongPressGesture(minimumDuration: 0.25)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named("navigationRail")))
            .onChanged { value in
                guard store.connectedProviders.count > 1 else { return }
                switch value {
                case .first(true):
                    break
                case .second(true, let drag):
                    guard let drag else { return }
                    if draggingProvider == nil {
                        draggingProvider = provider
                        dragStartIndex = store.connectedProviders.firstIndex(of: provider)
                        dragStartY = drag.location.y
                        dragCurrentY = drag.location.y
                        hoveredRoute = nil
                        suppressNextTap = true
                    }
                    guard draggingProvider == provider,
                          let startIndex = dragStartIndex else { return }
                    dragCurrentY = drag.location.y
                    let totalDelta = dragCurrentY - dragStartY
                    let count = store.connectedProviders.count
                    let targetIndex = min(max(0, startIndex + Int((totalDelta / rowPitch).rounded())), count - 1)
                    if let currentIndex = store.connectedProviders.firstIndex(of: provider),
                       targetIndex != currentIndex {
                        withAnimation(reduceMotion ? nil : reorderSwapAnimation) {
                            store.moveConnectedProvider(provider, to: targetIndex)
                        }
                    }
                default:
                    break
                }
            }
            .onEnded { _ in
                endProviderDrag()
            }
    }

    private func endProviderDrag() {
        withAnimation(reduceMotion ? nil : reorderDropAnimation) {
            draggingProvider = nil
            dragStartIndex = nil
            dragStartY = 0
            dragCurrentY = 0
        }
        DispatchQueue.main.async {
            suppressNextTap = false
        }
    }

    private func draggedItemBackground(for route: WorkspaceRoute) -> some View {
        let shape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.lg, style: .continuous)
        return Group {
            if store.route == route {
                shape.fill(selectionFill)
            } else {
                shape.fill(colorScheme == .dark
                    ? Color(red: 0.24, green: 0.25, blue: 0.27)
                    : Color(red: 0.89, green: 0.91, blue: 0.94))
            }
        }
    }

    private func selectionColor(for route: WorkspaceRoute) -> Color {
        if case .provider(let provider) = route { return provider.inboxThemeColor }
        return ObsidianTokens.primaryContainer
    }

    private func workspaceButton(title: String, icon: SolarIconName, route: WorkspaceRoute, isDragging: Bool = false) -> some View {
        let selected = store.route == route
        let shape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.lg, style: .continuous)
        return Button {
            if suppressNextTap {
                suppressNextTap = false
                return
            }
            store.navigate(to: route)
        } label: {
            HStack(spacing: 12) {
                Group {
                    if route == .provider(.messenger) {
                        MessengerBubbleLogo(size: 22)
                    } else if case .provider(let provider) = route {
                        ProviderMark(provider: provider, size: 24)
                    } else {
                        SolarIcon(name: icon, size: 20)
                    }
                }
                .frame(width: 24, height: 24)
                if isExpanded {
                    Text(title)
                        .font(.googleSans(size: 13.5, weight: selected ? .semibold : .medium))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                }
            }
            .foregroundStyle(selected ? .white : ObsidianTokens.onSurface(colorScheme))
            .padding(.horizontal, isExpanded ? 10 : 0)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: isExpanded ? .leading : .center)
            .frame(width: isExpanded ? nil : 44, height: isExpanded ? nil : 44)
            .background {
                ZStack {
                    if isDragging {
                        draggedItemBackground(for: route)
                    } else if selected && draggingProvider != nil {
                        shape.fill(selectionFill)
                    } else if !selected {
                        inactiveItemBackground
                    }
                    if !selected && draggingProvider == nil && hoveredRoute == route {
                        shape.fill(ObsidianTokens.surfaceHigh(colorScheme))
                    }
                }
                .allowsHitTesting(false)
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            guard draggingProvider == nil else {
                hoveredRoute = nil
                return
            }
            if hovering {
                hoveredRoute = route
            } else if hoveredRoute == route {
                hoveredRoute = nil
            }
        }
        .zIndex(selected ? 1 : 0)
        .overlay(alignment: .topTrailing) {
            if let count = badgeCount(for: route), count > 0 {
                Text(count > 99 ? "99+" : "\(count)")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced).monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(ObsidianTokens.error, in: Capsule())
                    .offset(x: 5, y: -5)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .help(title)
        .accessibilityLabel(title)
        .accessibilityValue(badgeCount(for: route).map { String($0) } ?? "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func badgeCount(for route: WorkspaceRoute) -> Int? {
        switch route {
        case .unified: store.allInboxUnreadBadgeCount
        case .provider(let provider): store.unreadBadgeCount(for: provider)
        }
    }

    private var inactiveItemBackground: some View {
        let shape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.lg, style: .continuous)
        return shape
            .fill(ObsidianTokens.surfaceContainer(colorScheme))
            .overlay {
                shape.strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
            }
    }

    @ViewBuilder
    private var updateButton: some View {
        if let version = updates.availableVersion {
            Button {
                updates.installUpdate()
            } label: {
                SolarIcon(name: .downloadMinimalistic, size: 14)
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background { updateButtonBackground }
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help(store.l10n.inbox.updateAvailable(version))
            .accessibilityLabel(store.l10n.inbox.updateAvailable(version))
        }
    }

    @ViewBuilder
    private var updateButtonBackground: some View {
        if !liquidGlassEnabled {
            Circle().fill(selectionBlue)
        } else if #available(macOS 26.0, *) {
            Circle()
                .fill(Color.clear)
                .glassEffect(.regular.tint(selectionBlue), in: Circle())
        } else {
            Circle()
                .fill(.regularMaterial)
                .overlay { Circle().fill(selectionBlue.opacity(0.75)) }
                .overlay { Circle().strokeBorder(Color.white.opacity(0.32), lineWidth: 0.75) }
        }
    }

    private var footer: some View {
        Group {
            if store.profile == nil && store.authState == .ready && !profileSkeletonTimedOut {
                if isExpanded {
                    HStack(spacing: 10) {
                        SkeletonCircle(size: 34)
                        VStack(alignment: .leading, spacing: 5) {
                            SkeletonBone(width: updates.availableVersion == nil ? 82 : 38, height: 11, cornerRadius: 4)
                            SkeletonBone(width: updates.availableVersion == nil ? 58 : 28, height: 9, cornerRadius: 4)
                        }
                        Spacer(minLength: 0)
                        updateButton
                        collapseButton
                    }
                    .padding(.horizontal, 4)
                } else {
                    VStack(spacing: 12) {
                        SkeletonCircle(size: 34)
                        collapseButton
                    }
                }
            } else if isExpanded {
                HStack(spacing: 10) {
                    profileAvatar(size: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(profileName)
                            .font(.googleSans(size: 12.5, weight: .semibold))
                            .lineLimit(1)
                        if let secondary = secondaryProfileLine, !secondary.isEmpty {
                            Text(secondary)
                                .font(.googleSans(size: 11, weight: .regular))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                    updateButton
                    collapseButton
                }
                .padding(.horizontal, 4)
            } else {
                VStack(spacing: 12) {
                    profileAvatar(size: 34)
                    collapseButton
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func profileAvatar(size: CGFloat) -> some View {
        Button {
            if store.activeProviderID == .zalo { showProfileMenu() }
            else { isProfileMenuPresented.toggle() }
        } label: {
            Group {
                if store.activeProviderID == .zalo, let zalo = store.zaloAdapter, !zalo.connectedStores.isEmpty {
                    let members = zalo.connectedStores.compactMap { accountStore -> ConversationAvatarMember? in
                        guard let account = accountStore.account else { return nil }
                        return ConversationAvatarMember(id: account, name: accountStore.profile?.name ?? "Zalo",
                                                        avatarURL: accountStore.profile?.avatarURL ?? "")
                    }
                    ConversationAvatarView(urlString: nil, title: "Zalo", members: members, size: size, memberCount: members.count)
                } else if let profile = store.profile,
                   !profile.name.isEmpty || profile.avatarURL != nil || profile.username != nil || profile.nickname != nil {
                    CachedAvatarView(urlString: profile.avatarURL, title: profile.name, size: size, onLoadFailure: {
                        store.refreshProfileAvatar()
                    })
                } else {
                    SolarIcon(name: .userCircle, size: size)
                        .foregroundStyle(.secondary)
                        .frame(width: size, height: size)
                }
            }
            .overlay {
                Circle()
                    .strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
            }
            .contentShape(Circle())
            .overlay(alignment: .bottomTrailing) {
                Circle()
                    .fill(ObsidianTokens.success)
                    .frame(width: 10, height: 10)
                    .overlay(Circle().stroke(ObsidianTokens.surfaceLowest(colorScheme), lineWidth: 2))
            }
            .overlay(alignment: .topTrailing) {
                if store.activeProviderID == .zalo,
                   store.zaloSession?.inactiveUnreadCounts.values.contains(where: { $0 > 0 }) == true {
                    Circle().fill(ObsidianTokens.error).frame(width: 9, height: 9)
                        .overlay(Circle().stroke(ObsidianTokens.surfaceLowest(colorScheme), lineWidth: 1.5))
                        .offset(x: 1, y: -1)
                }
            }
        }
        .buttonStyle(.plain)
        .background {
            GeometryReader { geometry in
                let frame = geometry.frame(in: .global)
                Color.clear.onAppear { profileAnchor = frame }
                    .onChange(of: frame) { _, value in profileAnchor = value }
            }.allowsHitTesting(false)
        }
        .help(store.l10n.inbox.accountMenu)
        .accessibilityLabel(store.l10n.inbox.accountMenu)
        .appPopover(isPresented: $isProfileMenuPresented, arrowEdge: .trailing) {
            VStack(alignment: .leading, spacing: 12) {
                Text(profileName)
                    .font(.googleSans(size: 13.5, weight: .semibold))
                    .lineLimit(1)
                Button {
                    isProfileMenuPresented = false
                    onOpenSettings()
                } label: {
                    Label(store.l10n.common.settings, systemImage: "gearshape")
                        .font(.googleSans(size: 12, weight: .medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }.buttonStyle(.plain)
                Divider()
                Button(role: .destructive) {
                    isProfileMenuPresented = false
                    store.signOut()
                } label: {
                    Label(store.l10n.signOut, systemImage: "rectangle.portrait.and.arrow.right")
                        .font(.googleSans(size: 12, weight: .medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }.buttonStyle(.plain)
            }
            .padding(14)
            .frame(width: 210)
        }
    }

    private func showProfileMenu() {
        var actions = [AppMenuAction(title: store.l10n.common.settings, icon: .settings) { onOpenSettings() }]
        if store.activeProviderID == .zalo, let zalo = store.zaloSession, let adapter = store.zaloAdapter {
            for accountStore in adapter.connectedStores {
                let slot = accountStore.fixedAccountSlot
                let name = accountStore.profile?.name ?? "Zalo"
                let avatar = AppMenuAvatar(url: accountStore.profile?.avatarURL, name: name)
                let signOut = AppMenuTrailingAction(title: "\(store.l10n.signOut) · \(name)", icon: .logout) {
                    pendingZaloSignOut = (slot: slot, name: name)
                }
                actions.append(AppMenuAction(title: name, icon: .userCircle, isSelected: slot == adapter.selectedSlotID,
                                             avatar: avatar, trailingAction: signOut) {
                    if slot != zalo.fixedAccountSlot { Task { await adapter.selectSlot(slot) } }
                })
            }
            actions.append(AppMenuAction(title: store.l10n.inbox.addAccount, icon: .addCircle, startsSection: true) {
                Task { await adapter.addAccount() }
            })
        }
        actionMenu.show(at: CGPoint(x: profileAnchor.maxX + 6, y: profileAnchor.maxY), actions: actions, width: 245, anchorBottom: true)
    }

    private var collapseButton: some View {
        let shape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.regular, style: .continuous)
        return Button {
            onToggleExpand()
        } label: {
            SolarIcon(name: isExpanded ? .panelLeftClose : .panelLeftOpen, size: 15)
                .frame(width: 36, height: 36)
                .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                .background(ObsidianTokens.surfaceContainer(colorScheme), in: shape)
                .overlay {
                    shape.strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                }
                .contentShape(shape)
        }
        .buttonStyle(ObsidianIconButtonStyle(size: 36, cornerRadius: ObsidianTokens.Radius.regular))
        .help(isExpanded ? "Collapse navigation" : "Expand navigation")
        .accessibilityLabel(isExpanded ? "Collapse navigation" : "Expand navigation")
    }
}

private extension Color {
    /// Trộn màu với `other` theo tỉ lệ `amount` (0...1). Kết quả luôn đặc (opacity = 1).
    func blended(with other: Color, amount: Double) -> Color {
        let a = NSColor(self).usingColorSpace(.sRGB) ?? .black
        let b = NSColor(other).usingColorSpace(.sRGB) ?? .white
        let t = min(max(amount, 0), 1)
        return Color(
            .sRGB,
            red:   Double(a.redComponent)   * (1 - t) + Double(b.redComponent)   * t,
            green: Double(a.greenComponent) * (1 - t) + Double(b.greenComponent) * t,
            blue:  Double(a.blueComponent)  * (1 - t) + Double(b.blueComponent)  * t,
            opacity: 1
        )
    }
}

/// A single path stretches between rows while the selection travels.
private struct RailSelectionShape: Shape {
    var position: CGFloat
    var movingDown: Bool
    var rowCount: Int

    var animatableData: CGFloat {
        get { position }
        set { position = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let p = min(max(0, position), CGFloat(max(0, rowCount - 1)))
        let fraction = p - floor(p)
        let stretch = sin(.pi * fraction) * 14
        let center = 22 + p * 52
        let top = center - 22 - stretch / 2
        let bottom = center + 22 + stretch / 2
        let topInset = movingDown ? stretch * 0.65 : 0
        let bottomInset = movingDown ? 0 : stretch * 0.65
        let r: CGFloat = ObsidianTokens.Radius.lg
        let w = rect.width
        let middle = (top + bottom) / 2
        var path = Path()
        path.move(to: CGPoint(x: topInset + r, y: top))
        path.addLine(to: CGPoint(x: w - topInset - r, y: top))
        path.addQuadCurve(to: CGPoint(x: w - topInset, y: top + r),
                          control: CGPoint(x: w - topInset, y: top))
        path.addCurve(to: CGPoint(x: w - bottomInset, y: bottom - r),
                      control1: CGPoint(x: w - topInset, y: middle),
                      control2: CGPoint(x: w - bottomInset, y: middle))
        path.addQuadCurve(to: CGPoint(x: w - bottomInset - r, y: bottom),
                          control: CGPoint(x: w - bottomInset, y: bottom))
        path.addLine(to: CGPoint(x: bottomInset + r, y: bottom))
        path.addQuadCurve(to: CGPoint(x: bottomInset, y: bottom - r),
                          control: CGPoint(x: bottomInset, y: bottom))
        path.addCurve(to: CGPoint(x: topInset, y: top + r),
                      control1: CGPoint(x: bottomInset, y: middle),
                      control2: CGPoint(x: topInset, y: middle))
        path.addQuadCurve(to: CGPoint(x: topInset + r, y: top),
                          control: CGPoint(x: topInset, y: top))
        path.closeSubpath()
        return path
    }
}
