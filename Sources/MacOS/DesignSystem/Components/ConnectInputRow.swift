import SwiftUI

enum ConnectFormMetrics {
    static let controlHeight: CGFloat = 38
    static let fontSize: CGFloat = 13
    static let cornerRadius: CGFloat = ObsidianTokens.Radius.regular
}

struct ConnectInputRow<Content: View>: View {
    let icon: SolarIconName
    let accent: Color
    let isFocused: Bool
    @ViewBuilder var content: () -> Content
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.regular, style: .continuous)
        return HStack(spacing: 9) {
            SolarIcon(name: icon, size: 14)
                .foregroundStyle(ObsidianTokens.outline(colorScheme))
                .frame(width: 18)
            content()
                .textFieldStyle(.plain)
                .font(.googleSans(size: ConnectFormMetrics.fontSize))
                .foregroundStyle(ObsidianTokens.onSurface(colorScheme))
        }
        .padding(.horizontal, 12)
        .frame(height: ConnectFormMetrics.controlHeight)
        .background(ObsidianTokens.surfaceContainer(colorScheme), in: shape)
        .overlay {
            shape.strokeBorder(
                isFocused ? ObsidianTokens.primaryAccent(colorScheme) : ObsidianTokens.outlineVariant(colorScheme),
                lineWidth: 1
            )
        }
    }
}

struct ConnectHelpPanel: View {
    let lines: [String]
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: ObsidianTokens.Radius.md, style: .continuous)
        return VStack(alignment: .leading, spacing: 6) {
            ForEach(lines, id: \.self) { line in Text(line) }
        }
        .font(.googleSans(size: 12, weight: .regular))
        .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(ObsidianTokens.surfaceContainer(colorScheme), in: shape)
        .overlay {
            shape.strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
        }
    }
}
