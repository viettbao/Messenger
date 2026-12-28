import AppKit
import SwiftUI

/// Exact design tokens from Stitch live `tailwind.config.js` (neutral zinc + steel-blue cobalt).
/// Dark mode matches every hex value verbatim; Light mode provides crisp neutral fallbacks.
enum ObsidianTokens {
    // MARK: - Surfaces (SwiftUI)

    static func surfaceLowest(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x121214) : Color(hex: 0xEEF0F4)
    }

    static func surface(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x18181B) : Color(hex: 0xF8F9FB)
    }

    static func surfaceLow(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x1F1F23) : Color(hex: 0xFFFFFF)
    }

    static func surfaceContainer(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x26262B) : Color(hex: 0xF1F3F6)
    }

    static func surfaceHigh(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x2E2E34) : Color(hex: 0xE6E9EF)
    }

    static func surfaceHighest(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x383840) : Color(hex: 0xD9DDE5)
    }

    // MARK: - Content & Borders (SwiftUI)

    static func onSurface(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0xF2F2F5) : Color(hex: 0x141720)
    }

    static func onSurfaceVariant(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0xACACB5) : Color(hex: 0x525866)
    }

    static func outline(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x96969F) : Color(hex: 0x6F7687)
    }

    static func outlineVariant(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x2D2D33) : Color(hex: 0xDDE1E8)
    }

    // MARK: - Accents & Semantic Colors (SwiftUI)

    static let primary = Color(hex: 0xB4CCEE)
    static let onPrimary = Color(hex: 0x0F2540)
    static let primaryContainer = Color(hex: 0x3A6BA8)
    static let onPrimaryContainer = Color.white
    static let secondary = Color(hex: 0xB8C9E0)
    static let secondaryContainer = Color(hex: 0x2D3F59)
    static let onSecondaryContainer = Color(hex: 0xD8E2FF)
    static let error = Color(hex: 0xC82822)
    static let success = Color(hex: 0x22C55E)
    static let warning = Color(hex: 0xF59E0B)

    static func primaryAccent(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? primary : primaryContainer
    }

    // MARK: - AppKit NSColor Equivalents

    static func nsSurfaceLow(_ isDark: Bool) -> NSColor {
        isDark ? NSColor(hex: 0x1F1F23) : NSColor(hex: 0xFFFFFF)
    }

    static func nsSurfaceContainer(_ isDark: Bool) -> NSColor {
        isDark ? NSColor(hex: 0x26262B) : NSColor(hex: 0xF1F3F6)
    }

    static func nsSurfaceHigh(_ isDark: Bool) -> NSColor {
        isDark ? NSColor(hex: 0x2E2E34) : NSColor(hex: 0xE6E9EF)
    }

    static func nsOnSurface(_ isDark: Bool) -> NSColor {
        isDark ? NSColor(hex: 0xF2F2F5) : NSColor(hex: 0x141720)
    }

    static func nsOnSurfaceVariant(_ isDark: Bool) -> NSColor {
        isDark ? NSColor(hex: 0xACACB5) : NSColor(hex: 0x525866)
    }

    static func nsOutline(_ isDark: Bool) -> NSColor {
        isDark ? NSColor(hex: 0x96969F) : NSColor(hex: 0x6F7687)
    }

    static func nsOutlineVariant(_ isDark: Bool) -> NSColor {
        isDark ? NSColor(hex: 0x2D2D33) : NSColor(hex: 0xDDE1E8)
    }

    static let nsPrimary = NSColor(hex: 0xB4CCEE)
    static let nsPrimaryContainer = NSColor(hex: 0x3A6BA8)

    // MARK: - Corner Radii (tailwind.config.js)

    enum Radius {
        static let sm: CGFloat = 6
        static let regular: CGFloat = 8
        static let md: CGFloat = 10
        static let lg: CGFloat = 12
        static let xl: CGFloat = 16
    }

    // MARK: - Dimensions

    enum Layout {
        static let titleBarHeight: CGFloat = 48
        static let railCollapsedWidth: CGFloat = 64
        static let railExpandedWidth: CGFloat = 190
        static let defaultSidebarWidth: CGFloat = 290
        static let threadInfoWidth: CGFloat = 280
        static let panelGap: CGFloat = 8
    }

    // MARK: - Motion (DESIGN.md — crisp, zero bounce)

    enum Motion {
        static let stateChange: Animation = .easeOut(duration: 0.10)
        static let panelTransition: Animation = .timingCurve(0.2, 0, 0, 1, duration: 0.18)
        static let overlayTransition: Animation = .easeOut(duration: 0.14)
    }
}

// MARK: - Reusable Stitch Button Styles (exact sizing + hover + press parity)

struct ObsidianPrimaryButtonStyle: ButtonStyle {
    var height: CGFloat = 34
    var horizontalPadding: CGFloat = 16
    var cornerRadius: CGFloat = ObsidianTokens.Radius.regular
    var fillsWidth: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        ObsidianPrimaryButtonBody(
            configuration: configuration,
            height: height,
            horizontalPadding: horizontalPadding,
            cornerRadius: cornerRadius,
            fillsWidth: fillsWidth
        )
    }

    private struct ObsidianPrimaryButtonBody: View {
        let configuration: ButtonStyle.Configuration
        let height: CGFloat
        let horizontalPadding: CGFloat
        let cornerRadius: CGFloat
        let fillsWidth: Bool
        @State private var isHovered = false
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            configuration.label
                .font(.googleSans(size: 12.5, weight: .medium))
                .foregroundStyle(isHovered && isEnabled ? ObsidianTokens.onPrimary : ObsidianTokens.onPrimaryContainer)
                .padding(.horizontal, horizontalPadding)
                .frame(maxWidth: fillsWidth ? .infinity : nil)
                .frame(height: height)
                .background(
                    isHovered && isEnabled ? ObsidianTokens.primary : ObsidianTokens.primaryContainer,
                    in: shape
                )
                .opacity(isEnabled ? (configuration.isPressed ? 0.88 : 1.0) : 0.45)
                .contentShape(shape)
                .onHover { isHovered = $0 }
                .animation(ObsidianTokens.Motion.stateChange, value: isHovered)
        }
    }
}

/// Square primary cobalt icon button (fixed width & height so SwiftUI never squeezes it into a pill).
struct ObsidianPrimaryIconButtonStyle: ButtonStyle {
    var size: CGFloat = 32
    var cornerRadius: CGFloat = ObsidianTokens.Radius.regular

    func makeBody(configuration: Configuration) -> some View {
        ObsidianPrimaryIconButtonBody(configuration: configuration, size: size, cornerRadius: cornerRadius)
    }

    private struct ObsidianPrimaryIconButtonBody: View {
        let configuration: ButtonStyle.Configuration
        let size: CGFloat
        let cornerRadius: CGFloat
        @State private var isHovered = false
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            configuration.label
                .foregroundStyle(isHovered && isEnabled ? ObsidianTokens.onPrimary : ObsidianTokens.onPrimaryContainer)
                .frame(width: size, height: size)
                .background(
                    isHovered && isEnabled ? ObsidianTokens.primary : ObsidianTokens.primaryContainer,
                    in: shape
                )
                .opacity(isEnabled ? (configuration.isPressed ? 0.86 : 1.0) : 0.45)
                .contentShape(shape)
                .onHover { isHovered = $0 }
                .animation(ObsidianTokens.Motion.stateChange, value: isHovered)
        }
    }
}

struct ObsidianSecondaryButtonStyle: ButtonStyle {
    var height: CGFloat = 34
    var horizontalPadding: CGFloat = 14
    var cornerRadius: CGFloat = ObsidianTokens.Radius.regular
    var fillsWidth: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        ObsidianSecondaryButtonBody(
            configuration: configuration,
            height: height,
            horizontalPadding: horizontalPadding,
            cornerRadius: cornerRadius,
            fillsWidth: fillsWidth
        )
    }

    private struct ObsidianSecondaryButtonBody: View {
        let configuration: ButtonStyle.Configuration
        let height: CGFloat
        let horizontalPadding: CGFloat
        let cornerRadius: CGFloat
        let fillsWidth: Bool
        @State private var isHovered = false
        @Environment(\.colorScheme) private var colorScheme
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            configuration.label
                .font(.googleSans(size: 12.5, weight: .medium))
                .foregroundStyle(ObsidianTokens.onSurface(colorScheme))
                .padding(.horizontal, horizontalPadding)
                .frame(maxWidth: fillsWidth ? .infinity : nil)
                .frame(height: height)
                .background(
                    isHovered && isEnabled
                        ? ObsidianTokens.surfaceHigh(colorScheme)
                        : ObsidianTokens.surfaceContainer(colorScheme),
                    in: shape
                )
                .overlay {
                    shape.strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                }
                .opacity(isEnabled ? (configuration.isPressed ? 0.88 : 1.0) : 0.45)
                .contentShape(shape)
                .onHover { isHovered = $0 }
                .animation(ObsidianTokens.Motion.stateChange, value: isHovered)
        }
    }
}

struct ObsidianIconButtonStyle: ButtonStyle {
    var size: CGFloat = 32
    var cornerRadius: CGFloat = ObsidianTokens.Radius.regular
    var isActive: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        ObsidianIconButtonBody(
            configuration: configuration,
            size: size,
            cornerRadius: cornerRadius,
            isActive: isActive
        )
    }

    private struct ObsidianIconButtonBody: View {
        let configuration: ButtonStyle.Configuration
        let size: CGFloat
        let cornerRadius: CGFloat
        let isActive: Bool
        @State private var isHovered = false
        @Environment(\.colorScheme) private var colorScheme
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            configuration.label
                .foregroundStyle(
                    isActive
                        ? ObsidianTokens.primaryAccent(colorScheme)
                        : (isHovered && isEnabled ? ObsidianTokens.onSurface(colorScheme) : ObsidianTokens.onSurfaceVariant(colorScheme))
                )
                .frame(width: size, height: size)
                .background(
                    isActive || (isHovered && isEnabled)
                        ? ObsidianTokens.surfaceHigh(colorScheme)
                        : ObsidianTokens.surfaceContainer(colorScheme),
                    in: shape
                )
                .overlay {
                    shape.strokeBorder(
                        isActive ? ObsidianTokens.primaryAccent(colorScheme).opacity(0.6) : ObsidianTokens.outlineVariant(colorScheme),
                        lineWidth: 1
                    )
                }
                .opacity(isEnabled ? (configuration.isPressed ? 0.86 : 1.0) : 0.45)
                .contentShape(shape)
                .onHover { isHovered = $0 }
                .animation(ObsidianTokens.Motion.stateChange, value: isHovered)
        }
    }
}

/// Reusable 12x12 viewfinder corner brackets matching Stitch QR frame cards.
struct ObsidianViewfinderBrackets: View {
    let color: Color
    var length: CGFloat = 12
    var thickness: CGFloat = 2
    var radius: CGFloat = 16

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            Path { p in
                p.move(to: CGPoint(x: 1, y: length))
                p.addLine(to: CGPoint(x: 1, y: radius * 0.5))
                p.addQuadCurve(to: CGPoint(x: radius * 0.5, y: 1), control: CGPoint(x: 1, y: 1))
                p.addLine(to: CGPoint(x: length, y: 1))
                p.move(to: CGPoint(x: w - length, y: 1))
                p.addLine(to: CGPoint(x: w - radius * 0.5, y: 1))
                p.addQuadCurve(to: CGPoint(x: w - 1, y: radius * 0.5), control: CGPoint(x: w - 1, y: 1))
                p.addLine(to: CGPoint(x: w - 1, y: length))
                p.move(to: CGPoint(x: 1, y: h - length))
                p.addLine(to: CGPoint(x: 1, y: h - radius * 0.5))
                p.addQuadCurve(to: CGPoint(x: radius * 0.5, y: h - 1), control: CGPoint(x: 1, y: h - 1))
                p.addLine(to: CGPoint(x: length, y: h - 1))
                p.move(to: CGPoint(x: w - length, y: h - 1))
                p.addLine(to: CGPoint(x: w - radius * 0.5, y: h - 1))
                p.addQuadCurve(to: CGPoint(x: w - 1, y: h - radius * 0.5), control: CGPoint(x: w - 1, y: h - 1))
                p.addLine(to: CGPoint(x: w - 1, y: h - length))
            }
            .stroke(color, style: StrokeStyle(lineWidth: thickness, lineCap: .round))
        }
    }
}

private extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}

private extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1.0) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: alpha
        )
    }
}
