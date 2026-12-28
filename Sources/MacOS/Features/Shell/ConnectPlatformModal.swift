import SwiftUI

enum ConnectPlatformOptions {
    static func available(_ providers: [MessagingProviderID], connected: [MessagingProviderID]) -> [MessagingProviderID] {
        providers.filter { $0 == .zalo || !connected.contains($0) }
    }
}

struct ConnectModalStateObserver: ViewModifier {
    let store: WorkspaceStore
    @Binding var selected: MessagingProviderID
    @Binding var movingForward: Bool
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content
            .onChange(of: store.zaloAdapter?.pendingLoginSlotID) { previous, pending in
                if pending != nil {
                    selected = .zalo
                    movingForward = true
                    withAnimation(.easeInOut(duration: 0.18)) { isPresented = true }
                } else if previous != nil, isPresented, selected == .zalo {
                    withAnimation(.easeInOut(duration: 0.18)) { isPresented = false }
                }
            }
            .onChange(of: selected) { previous, selected in
                if previous == .zalo, selected != .zalo {
                    store.zaloAdapter?.closePendingLogin()
                }
            }
            .onChange(of: store.connectedProviders) { previous, connected in
                store.reconcileConnectedProviders()
                // Zalo finishes its import prompt after the account becomes connected.
                if isPresented, selected != .zalo, !previous.contains(selected), connected.contains(selected) {
                    isPresented = false
                }
            }
    }
}

/// An in-window connect surface with a fixed size and scrollable form content.
struct ConnectPlatformModal: View {
    let store: WorkspaceStore
    @Binding var selected: MessagingProviderID
    @Binding var movingForward: Bool
    let onClose: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    private var available: [MessagingProviderID] {
        ConnectPlatformOptions.available(store.availableProviders, connected: store.connectedProviders)
    }

    private func move(_ delta: Int) {
        guard let index = available.firstIndex(of: selected), !available.isEmpty else { return }
        movingForward = delta > 0
        selected = available[(index + delta + available.count) % available.count]
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.xl, style: .continuous)
        return GeometryReader { geometry in
            ZStack {
                Color.black.opacity(0.62)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onClose)

                HStack(spacing: 16) {
                    if available.count > 1 {
                        Button { move(-1) } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .buttonStyle(ObsidianIconButtonStyle(size: 40, cornerRadius: 20))
                        .accessibilityLabel("Previous platform")
                    }

                    VStack(spacing: 0) {
                        ZStack {
                            ConnectProviderHeader(provider: selected, movingForward: movingForward)
                            HStack(spacing: 8) {
                                Spacer()
                                Text("Esc")
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(
                                        ObsidianTokens.surfaceHigh(colorScheme),
                                        in: RoundedRectangle(cornerRadius: ObsidianTokens.Radius.sm, style: .continuous)
                                    )
                                    .overlay {
                                        RoundedRectangle(cornerRadius: ObsidianTokens.Radius.sm, style: .continuous)
                                            .strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                                    }
                                Button(action: onClose) {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 12, weight: .semibold))
                                }
                                .buttonStyle(ObsidianIconButtonStyle(size: 32, cornerRadius: ObsidianTokens.Radius.regular))
                                .keyboardShortcut(.cancelAction)
                                .accessibilityLabel(store.l10n.common.close)
                            }
                        }
                        .padding(.horizontal, 16)
                        .frame(height: 50)
                        .background(ObsidianTokens.surfaceLow(colorScheme))
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(ObsidianTokens.outlineVariant(colorScheme))
                                .frame(height: 1)
                        }

                        ProviderConnectCarousel(store: store, selected: $selected, movingForward: $movingForward,
                                                available: available, modal: true, showsArrows: false, onConnected: onClose)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(ObsidianTokens.surface(colorScheme))
                    }
                    .frame(width: max(0, min(680, geometry.size.width - 140)),
                           height: max(0, min(680, geometry.size.height - 48)))
                    .background(ObsidianTokens.surfaceLow(colorScheme), in: shape)
                    .clipShape(shape)
                    .overlay {
                        shape.strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                            .allowsHitTesting(false)
                    }
                    .shadow(color: .black.opacity(0.28), radius: 16, y: 8)

                    if available.count > 1 {
                        Button { move(1) } label: {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .buttonStyle(ObsidianIconButtonStyle(size: 40, cornerRadius: 20))
                        .accessibilityLabel("Next platform")
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea()
    }
}
