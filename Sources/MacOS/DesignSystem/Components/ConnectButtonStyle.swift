import SwiftUI

struct ConnectButtonStyle: ButtonStyle {
    let tint: Color
    var fillsWidth = true
    var isSecondary = false
    var solidSecondaryFill = Color(nsColor: .controlBackgroundColor)
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.regular, style: .continuous)
        configuration.label
            .font(.googleSans(size: 13, weight: .semibold))
            .frame(height: 38)
            .foregroundStyle(isSecondary ? ObsidianTokens.onSurface(colorScheme) : ObsidianTokens.onPrimaryContainer)
            .padding(.horizontal, 18)
            .frame(maxWidth: fillsWidth ? .infinity : nil)
            .background(
                isSecondary ? ObsidianTokens.surfaceContainer(colorScheme) : ObsidianTokens.primaryContainer,
                in: shape
            )
            .overlay {
                if isSecondary {
                    shape.strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                }
            }
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(ObsidianTokens.Motion.stateChange, value: configuration.isPressed)
    }
}
