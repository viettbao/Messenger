import SwiftUI

/// Sleek centered Topbar Pill replacing the legacy vertical left rail,
/// matching the latest Stitch `UnifiedInboxTopbar` / `ChatDetail` / `Settings` design.
struct WorkspaceTopBarView: View {
    @Bindable var store: WorkspaceStore
    let isSettingsOpen: Bool
    let onOpenSettings: () -> Void
    let onAddProvider: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isProfileMenuPresented = false
    @State private var hoveredRoute: WorkspaceRoute?

    private var profileName: String {
        if let name = store.profile?.name, !name.isEmpty { return name }
        return "Messenger"
    }

    private var canAddProvider: Bool {
        !ConnectPlatformOptions.available(store.availableProviders, connected: store.connectedProviders).isEmpty
    }

    var body: some View {
        ZStack {
            // Centered Channel Switcher Pill
            channelSwitcherPill

            // Trailing Profile Pill + Settings Button
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                if store.hasConnectedAccount {
                    profilePill
                    settingsButton
                }
            }
            .padding(.trailing, ObsidianTokens.Layout.panelGap)
        }
        .frame(maxWidth: .infinity)
        .frame(height: ObsidianTokens.Layout.titleBarHeight)
        .background {
            WindowTrafficLightAligner(
                titleBarHeight: ObsidianTokens.Layout.titleBarHeight,
                leadingPadding: 14
            )
            .allowsHitTesting(false)
        }
        .ignoresSafeArea(.container, edges: .top)
    }

    private var channelSwitcherPill: some View {
        let containerShape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.md, style: .continuous)
        return HStack(spacing: 2) {
            // All Inboxes Tab
            topbarChannelTab(
                route: .unified,
                title: store.allInboxTitle,
                badgeCount: store.allInboxUnreadBadgeCount
            ) {
                SolarIcon(name: .inboxIn, size: 14)
            }

            // Connected Providers
            ForEach(store.connectedProviders) { provider in
                topbarChannelTab(
                    route: .provider(provider),
                    title: provider.title,
                    badgeCount: store.unreadBadgeCount(for: provider)
                ) {
                    ProviderMark(provider: provider, size: 14)
                }
            }

            // Add Channel Button
            if canAddProvider {
                Rectangle()
                    .fill(ObsidianTokens.outlineVariant(colorScheme))
                    .frame(width: 1, height: 18)
                    .padding(.horizontal, 4)

                Button(action: onAddProvider) {
                    HStack(spacing: 5) {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .semibold))
                        Text(store.l10n.isVietnamese ? "Thêm kênh" : "Add")
                            .font(.googleSans(size: 12, weight: .medium))
                    }
                    .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .contentShape(RoundedRectangle(cornerRadius: ObsidianTokens.Radius.regular, style: .continuous))
                }
                .buttonStyle(.plain)
                .help(store.l10n.inbox.addPlatform)
                .accessibilityLabel(store.l10n.inbox.addPlatform)
            }
        }
        .padding(3)
        .background(ObsidianTokens.surfaceLow(colorScheme), in: containerShape)
        .overlay {
            containerShape.strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
        }
    }

    @ViewBuilder
    private func topbarChannelTab<Icon: View>(
        route: WorkspaceRoute,
        title: String,
        badgeCount: Int?,
        @ViewBuilder icon: () -> Icon
    ) -> some View {
        let isSelected = !isSettingsOpen && store.route == route
        let isHovered = hoveredRoute == route
        let tabShape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.sm + 1, style: .continuous)

        Button {
            store.navigate(to: route)
        } label: {
            HStack(spacing: 6) {
                icon()
                    .frame(width: 14, height: 14)
                Text(title)
                    .font(.googleSans(size: 12, weight: isSelected ? .semibold : .medium))
                    .lineLimit(1)

                if let count = badgeCount, count > 0 {
                    Text(count > 99 ? "99+" : "\(count)")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced).monospacedDigit())
                        .foregroundStyle(isSelected ? ObsidianTokens.onPrimaryContainer : ObsidianTokens.onSurface(colorScheme))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(
                            isSelected
                                ? Color.black.opacity(0.28)
                                : ObsidianTokens.surfaceHigh(colorScheme),
                            in: Capsule()
                        )
                } else if case .provider = route {
                    Circle()
                        .fill(ObsidianTokens.success)
                        .frame(width: 5, height: 5)
                }
            }
            .foregroundStyle(
                isSelected
                    ? ObsidianTokens.onPrimaryContainer
                    : (isHovered ? ObsidianTokens.onSurface(colorScheme) : ObsidianTokens.onSurfaceVariant(colorScheme))
            )
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(
                isSelected
                    ? ObsidianTokens.primaryContainer
                    : (isHovered ? ObsidianTokens.surfaceContainer(colorScheme) : Color.clear),
                in: tabShape
            )
            .contentShape(tabShape)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            if hovering { hoveredRoute = route }
            else if hoveredRoute == route { hoveredRoute = nil }
        }
        .animation(ObsidianTokens.Motion.stateChange, value: isHovered)
        .animation(ObsidianTokens.Motion.stateChange, value: isSelected)
    }

    private var profilePill: some View {
        Button {
            isProfileMenuPresented.toggle()
        } label: {
            HStack(spacing: 7) {
                ZStack(alignment: .bottomTrailing) {
                    if let profile = store.profile,
                       !profile.name.isEmpty || profile.avatarURL != nil {
                        CachedAvatarView(urlString: profile.avatarURL, title: profile.name, size: 20, onLoadFailure: {
                            store.refreshProfileAvatar()
                        })
                    } else {
                        SolarIcon(name: .userCircle, size: 20)
                            .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                    }
                    Circle()
                        .fill(ObsidianTokens.success)
                        .frame(width: 7, height: 7)
                        .overlay(Circle().stroke(ObsidianTokens.surfaceLow(colorScheme), lineWidth: 1.5))
                }
                Text(profileName)
                    .font(.googleSans(size: 12, weight: .medium))
                    .foregroundStyle(ObsidianTokens.onSurface(colorScheme))
                    .lineLimit(1)
            }
            .padding(.leading, 6)
            .padding(.trailing, 11)
            .frame(height: 32)
            .background(ObsidianTokens.surfaceLow(colorScheme), in: Capsule())
            .overlay {
                Capsule().strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(store.l10n.inbox.accountMenu)
        .appPopover(isPresented: $isProfileMenuPresented, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 10) {
                Text(profileName)
                    .font(.googleSans(size: 13, weight: .semibold))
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
            .frame(width: 200)
        }
    }

    private var settingsButton: some View {
        Button(action: onOpenSettings) {
            Image(systemName: "slider.horizontal.3")
                .font(.system(size: 13, weight: .medium))
        }
        .buttonStyle(
            ObsidianIconButtonStyle(
                size: 32,
                cornerRadius: ObsidianTokens.Radius.regular,
                isActive: isSettingsOpen
            )
        )
        .help(store.l10n.common.settings)
        .accessibilityLabel(store.l10n.common.settings)
    }
}

/// Vertically centers the macOS traffic light buttons inside the custom Topbar height
/// and aligns their leading inset with the floating panel margin.
private struct WindowTrafficLightAligner: NSViewRepresentable {
    let titleBarHeight: CGFloat
    let leadingPadding: CGFloat

    func makeNSView(context: Context) -> AlignerView {
        let view = AlignerView()
        view.titleBarHeight = titleBarHeight
        view.leadingPadding = leadingPadding
        return view
    }

    func updateNSView(_ nsView: AlignerView, context: Context) {
        nsView.titleBarHeight = titleBarHeight
        nsView.leadingPadding = leadingPadding
        nsView.realign()
    }

    final class AlignerView: NSView {
        var titleBarHeight: CGFloat = 48
        var leadingPadding: CGFloat = 14
        private nonisolated(unsafe) var resizeToken: NSObjectProtocol?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let token = resizeToken {
                NotificationCenter.default.removeObserver(token)
                resizeToken = nil
            }
            guard let window else { return }
            resizeToken = NotificationCenter.default.addObserver(
                forName: NSWindow.didResizeNotification,
                object: window,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.realign() }
            }
            DispatchQueue.main.async { [weak self] in self?.realign() }
        }

        deinit {
            if let token = resizeToken {
                NotificationCenter.default.removeObserver(token)
            }
        }

        func realign() {
            guard let window,
                  let closeBtn = window.standardWindowButton(.closeButton),
                  let miniBtn = window.standardWindowButton(.miniaturizeButton),
                  let zoomBtn = window.standardWindowButton(.zoomButton),
                  let titlebarView = closeBtn.superview else { return }
            let spacing: CGFloat = 8
            let buttonHeight = closeBtn.frame.height
            let targetY = titlebarView.bounds.height - (titleBarHeight + buttonHeight) * 0.5
            let buttons = [closeBtn, miniBtn, zoomBtn]
            var cursorX = leadingPadding
            for btn in buttons {
                var frame = btn.frame
                frame.origin.x = round(cursorX)
                frame.origin.y = round(max(0, targetY))
                btn.setFrameOrigin(frame.origin)
                cursorX += frame.width + spacing
            }
        }
    }
}
