// Port of src/index.css and design/Review.html theme tokens
// Evidence: apps/Cat-learn/src/index.css, apps/Cat-learn/design/Review.html

import SwiftUI

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch cleaned.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 215, 0, 112)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: Double(a) / 255.0
        )
    }
}

public struct TrackPalette: Equatable, Sendable {
    public let primaryHex: String
    public let onPrimaryHex: String
    public let primarySoftHex: String
    public let onPrimarySoftHex: String
    public let backgroundHex: String
    public let surfaceHex: String
    public let surface2Hex: String
    public let onSurface2Hex: String
    public let inkHex: String
    public let ink2Hex: String
    public let lineHex: String
    public let inverseHex: String
    public let onInverseHex: String
    public let secondaryHex: String
    public let onSecondaryHex: String
    public let tertiaryHex: String
    public let onTertiaryHex: String
    public let successHex: String
    public let onSuccessHex: String
    public let warningHex: String
    public let onWarningHex: String
    public let dangerHex: String
    public let onDangerHex: String

    public var primary: Color { Color(hex: primaryHex) }
    public var onPrimary: Color { Color(hex: onPrimaryHex) }
    public var primarySoft: Color { Color(hex: primarySoftHex) }
    public var onPrimarySoft: Color { Color(hex: onPrimarySoftHex) }
    public var background: Color { Color(hex: backgroundHex) }
    public var surface: Color { Color(hex: surfaceHex) }
    public var surface2: Color { Color(hex: surface2Hex) }
    public var onSurface2: Color { Color(hex: onSurface2Hex) }
    public var ink: Color { Color(hex: inkHex) }
    public var ink2: Color { Color(hex: ink2Hex) }
    public var line: Color { Color(hex: lineHex) }
    public var inverse: Color { Color(hex: inverseHex) }
    public var onInverse: Color { Color(hex: onInverseHex) }
    public var secondary: Color { Color(hex: secondaryHex) }
    public var onSecondary: Color { Color(hex: onSecondaryHex) }
    public var tertiary: Color { Color(hex: tertiaryHex) }
    public var onTertiary: Color { Color(hex: onTertiaryHex) }
    public var success: Color { Color(hex: successHex) }
    public var onSuccess: Color { Color(hex: onSuccessHex) }
    public var warning: Color { Color(hex: warningHex) }
    public var onWarning: Color { Color(hex: onWarningHex) }
    public var danger: Color { Color(hex: dangerHex) }
    public var onDanger: Color { Color(hex: onDangerHex) }

    // Evidence: src/index.css :root, [data-track], .dark rules (L4-133)
    public static func palette(for track: TrackKey, darkMode: Bool) -> TrackPalette {
        if !darkMode {
            switch track {
            case .jlpt:
                return TrackPalette(
                    primaryHex: "#D70070", onPrimaryHex: "#FFFFFF",
                    primarySoftHex: "#FFDEE7", onPrimarySoftHex: "#331820",
                    backgroundHex: "#FFF3F6", surfaceHex: "#FFFDFE",
                    surface2Hex: "#FFE7ED", onSurface2Hex: "#331820",
                    inkHex: "#331820", ink2Hex: "#6D585D",
                    lineHex: "#EAD7DC", inverseHex: "#4D132A", onInverseHex: "#FFFDFE",
                    secondaryHex: "#7DC852", onSecondaryHex: "#331820",
                    tertiaryHex: "#A77BE8", onTertiaryHex: "#331820",
                    successHex: "#217B44", onSuccessHex: "#FFFFFF",
                    warningHex: "#AB6C00", onWarningHex: "#0D0D0D",
                    dangerHex: "#BE423F", onDangerHex: "#FFFFFF"
                )
            case .toeic:
                return TrackPalette(
                    primaryHex: "#B84A00", onPrimaryHex: "#FFFFFF",
                    primarySoftHex: "#FFE8D6", onPrimarySoftHex: "#362012",
                    backgroundHex: "#FFF8F1", surfaceHex: "#FFFCF8",
                    surface2Hex: "#FFEFDF", onSurface2Hex: "#362012",
                    inkHex: "#362012", ink2Hex: "#6E5646",
                    lineHex: "#ECD8C6", inverseHex: "#4E2308", onInverseHex: "#FFFDFE",
                    secondaryHex: "#7DC852", onSecondaryHex: "#331820",
                    tertiaryHex: "#A77BE8", onTertiaryHex: "#331820",
                    successHex: "#217B44", onSuccessHex: "#FFFFFF",
                    warningHex: "#AB6C00", onWarningHex: "#0D0D0D",
                    dangerHex: "#BE423F", onDangerHex: "#FFFFFF"
                )
            case .hsk:
                return TrackPalette(
                    primaryHex: "#C8281E", onPrimaryHex: "#FFFFFF",
                    primarySoftHex: "#FFE0DC", onPrimarySoftHex: "#381816",
                    backgroundHex: "#FFF4F2", surfaceHex: "#FFFDFC",
                    surface2Hex: "#FFEAE6", onSurface2Hex: "#381816",
                    inkHex: "#381816", ink2Hex: "#6F5250",
                    lineHex: "#ECCFD0", inverseHex: "#52120E", onInverseHex: "#FFFDFE",
                    secondaryHex: "#7DC852", onSecondaryHex: "#331820",
                    tertiaryHex: "#A77BE8", onTertiaryHex: "#331820",
                    successHex: "#217B44", onSuccessHex: "#FFFFFF",
                    warningHex: "#AB6C00", onWarningHex: "#0D0D0D",
                    dangerHex: "#BE423F", onDangerHex: "#FFFFFF"
                )
            case .topik:
                return TrackPalette(
                    primaryHex: "#9D286B", onPrimaryHex: "#FFFFFF",
                    primarySoftHex: "#F9DFF0", onPrimarySoftHex: "#34182A",
                    backgroundHex: "#FDF3FA", surfaceHex: "#FFFCFE",
                    surface2Hex: "#F7E6F2", onSurface2Hex: "#34182A",
                    inkHex: "#34182A", ink2Hex: "#694F60",
                    lineHex: "#E7D2E0", inverseHex: "#4A1234", onInverseHex: "#FFFDFE",
                    secondaryHex: "#7DC852", onSecondaryHex: "#331820",
                    tertiaryHex: "#A77BE8", onTertiaryHex: "#331820",
                    successHex: "#217B44", onSuccessHex: "#FFFFFF",
                    warningHex: "#AB6C00", onWarningHex: "#0D0D0D",
                    dangerHex: "#BE423F", onDangerHex: "#FFFFFF"
                )
            }
        } else {
            switch track {
            case .jlpt:
                return TrackPalette(
                    primaryHex: "#F0529C", onPrimaryHex: "#1A0D12",
                    primarySoftHex: "#4A1D33", onPrimarySoftHex: "#FCEEF3",
                    backgroundHex: "#1B1015", surfaceHex: "#26171E",
                    surface2Hex: "#331E28", onSurface2Hex: "#FCEEF3",
                    inkHex: "#FCEEF3", ink2Hex: "#CFAEB9",
                    lineHex: "#4B2D3A", inverseHex: "#3D1528", onInverseHex: "#FFFDFE",
                    secondaryHex: "#7DC852", onSecondaryHex: "#331820",
                    tertiaryHex: "#A77BE8", onTertiaryHex: "#331820",
                    successHex: "#217B44", onSuccessHex: "#FFFFFF",
                    warningHex: "#AB6C00", onWarningHex: "#0D0D0D",
                    dangerHex: "#BE423F", onDangerHex: "#FFFFFF"
                )
            case .toeic:
                return TrackPalette(
                    primaryHex: "#F08A38", onPrimaryHex: "#1A0D12",
                    primarySoftHex: "#472811", onPrimarySoftHex: "#FDF3EA",
                    backgroundHex: "#1A130D", surfaceHex: "#251B13",
                    surface2Hex: "#32241A", onSurface2Hex: "#FDF3EA",
                    inkHex: "#FDF3EA", ink2Hex: "#CEB6A2",
                    lineHex: "#493525", inverseHex: "#3D200B", onInverseHex: "#FFFDFE",
                    secondaryHex: "#7DC852", onSecondaryHex: "#331820",
                    tertiaryHex: "#A77BE8", onTertiaryHex: "#331820",
                    successHex: "#217B44", onSuccessHex: "#FFFFFF",
                    warningHex: "#AB6C00", onWarningHex: "#0D0D0D",
                    dangerHex: "#BE423F", onDangerHex: "#FFFFFF"
                )
            case .hsk:
                return TrackPalette(
                    primaryHex: "#EE5D52", onPrimaryHex: "#1A0D12",
                    primarySoftHex: "#4A1C19", onPrimarySoftHex: "#FDEEEA",
                    backgroundHex: "#1B1110", surfaceHex: "#261817",
                    surface2Hex: "#34201E", onSurface2Hex: "#FDEEEA",
                    inkHex: "#FDEEEA", ink2Hex: "#CFAEA9",
                    lineHex: "#4B2E2B", inverseHex: "#3F1411", onInverseHex: "#FFFDFE",
                    secondaryHex: "#7DC852", onSecondaryHex: "#331820",
                    tertiaryHex: "#A77BE8", onTertiaryHex: "#331820",
                    successHex: "#217B44", onSuccessHex: "#FFFFFF",
                    warningHex: "#AB6C00", onWarningHex: "#0D0D0D",
                    dangerHex: "#BE423F", onDangerHex: "#FFFFFF"
                )
            case .topik:
                return TrackPalette(
                    primaryHex: "#D96CB0", onPrimaryHex: "#1A0D12",
                    primarySoftHex: "#431D38", onPrimarySoftHex: "#FBEFF8",
                    backgroundHex: "#191018", surfaceHex: "#241723",
                    surface2Hex: "#311F2F", onSurface2Hex: "#FBEFF8",
                    inkHex: "#FBEFF8", ink2Hex: "#CAAEC3",
                    lineHex: "#472D43", inverseHex: "#3A1432", onInverseHex: "#FFFDFE",
                    secondaryHex: "#7DC852", onSecondaryHex: "#331820",
                    tertiaryHex: "#A77BE8", onTertiaryHex: "#331820",
                    successHex: "#217B44", onSuccessHex: "#FFFFFF",
                    warningHex: "#AB6C00", onWarningHex: "#0D0D0D",
                    dangerHex: "#BE423F", onDangerHex: "#FFFFFF"
                )
            }
        }
    }
}

// Evidence: src/index.css type scale tokens (L186-199)
public enum CatFont {
    public static let displayLg = Font.system(size: 36, weight: .heavy, design: .rounded)
    public static let displayLgMobile = Font.system(size: 30, weight: .heavy, design: .rounded)
    public static let headlineLg = Font.system(size: 28, weight: .bold, design: .rounded)
    public static let headlineMd = Font.system(size: 22, weight: .bold, design: .rounded)
    public static let headlineSm = Font.system(size: 18, weight: .bold, design: .rounded)
    public static let titleLg = Font.system(size: 16, weight: .bold, design: .default)
    public static let titleMd = Font.system(size: 15, weight: .semibold, design: .default)
    public static let bodyLg = Font.system(size: 16, weight: .regular, design: .default)
    public static let bodyMd = Font.system(size: 14, weight: .regular, design: .default)
    public static let bodySm = Font.system(size: 12, weight: .medium, design: .default)
    public static let labelLg = Font.system(size: 14, weight: .bold, design: .default)
    public static let labelMd = Font.system(size: 12, weight: .semibold, design: .default)
    public static let labelSm = Font.system(size: 11, weight: .semibold, design: .default)
}

public struct PressScaleButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
