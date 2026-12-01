import AppKit
import ClipDockCore
import SwiftUI

public extension Color {
    init(light: Color, dark: Color) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(dark) : NSColor(light)
        })
    }

    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    init?(hexString: String) {
        guard let value = Theme.parseHex(hexString) else { return nil }
        self.init(hex: value)
    }
}

public struct TypeTagStyle: Sendable {
    public let label: String
    public let symbolName: String
    public let color: Color

    public init(label: String, symbolName: String, color: Color) {
        self.label = label
        self.symbolName = symbolName
        self.color = color
    }
}

public enum Theme {
    // MARK: - "Clip Blue" Color Tokens (PRD Section 9.1)

    public static let accent        = Color(light: Color(hex: 0x3B6CF6), dark: Color(hex: 0x6C8FFF))
    public static let accentHover   = Color(light: Color(hex: 0x2F58D4), dark: Color(hex: 0x8AA6FF))
    public static let accentSoft    = Color(light: Color(hex: 0xE8EEFE), dark: Color(hex: 0x232C4A))
    public static let onAccent      = Color(light: .white,               dark: Color(hex: 0x0E1220))
    public static let background    = Color(light: Color(hex: 0xF6F7FA), dark: Color(hex: 0x14161B))
    public static let surface       = Color(light: .white,               dark: Color(hex: 0x1E2128))
    public static let surfaceRaised = Color(light: .white,               dark: Color(hex: 0x262A33))
    public static let border        = Color(light: Color(hex: 0xE2E5EC), dark: Color(hex: 0x2D323C))
    public static let textPrimary   = Color(light: Color(hex: 0x14171F), dark: Color(hex: 0xECEEF3))
    public static let textSecondary = Color(light: Color(hex: 0x5B6270), dark: Color(hex: 0xA0A7B5))
    public static let textTertiary  = Color(light: Color(hex: 0x8A91A0), dark: Color(hex: 0x6F7685))
    public static let success       = Color(light: Color(hex: 0x1F9D6B), dark: Color(hex: 0x3DD598))
    public static let warning       = Color(light: Color(hex: 0xD98A00), dark: Color(hex: 0xF5B83D))
    public static let danger        = Color(light: Color(hex: 0xD93C45), dark: Color(hex: 0xFF6B73))
    public static let pin           = Color(light: Color(hex: 0xE8A317), dark: Color(hex: 0xF5C451))
    public static let sensitive     = Color(light: Color(hex: 0xB4234D), dark: Color(hex: 0xFF7A9C))
    public static let queue         = Color(light: Color(hex: 0x0E8FA3), dark: Color(hex: 0x4FD1E5))

    // MARK: - Item-Type Tags (icon + label, never color alone)

    public static func tag(for type: ClipItemType) -> TypeTagStyle {
        switch type {
        case .text:
            TypeTagStyle(
                label: "Text",
                symbolName: "doc.text",
                color: Color(light: Color(hex: 0x5B6270), dark: Color(hex: 0xA0A7B5))
            )
        case .richText:
            TypeTagStyle(
                label: "Rich Text",
                symbolName: "doc.richtext",
                color: Color(light: Color(hex: 0x5B6270), dark: Color(hex: 0xA0A7B5))
            )
        case .link:
            TypeTagStyle(
                label: "Link",
                symbolName: "link",
                color: Color(light: Color(hex: 0x0E8FA3), dark: Color(hex: 0x4FD1E5))
            )
        case .image:
            TypeTagStyle(
                label: "Image",
                symbolName: "photo",
                color: Color(light: Color(hex: 0x8B5CF6), dark: Color(hex: 0xB39DFF))
            )
        case .code:
            TypeTagStyle(
                label: "Code",
                symbolName: "chevron.left.forwardslash.chevron.right",
                color: Color(light: Color(hex: 0xE5701A), dark: Color(hex: 0xFFA45C))
            )
        case .file:
            TypeTagStyle(
                label: "File",
                symbolName: "doc",
                color: Color(light: Color(hex: 0x8A6A3F), dark: Color(hex: 0xD2A972))
            )
        case .color:
            TypeTagStyle(
                label: "Color",
                symbolName: "paintpalette",
                color: Color(light: Color(hex: 0xD6409F), dark: Color(hex: 0xFF7CC8))
            )
        }
    }

    // MARK: - Pinboard Palette

    public static let pinboardHexColors: [String] = [
        "#3B6CF6", "#8B5CF6", "#D6409F", "#E5701A",
        "#1F9D6B", "#0E8FA3", "#E8A317", "#5B6270",
    ]

    public static func parseHex(_ raw: String) -> UInt32? {
        let stripped = raw.hasPrefix("#") ? String(raw.dropFirst()) : raw
        guard stripped.count == 6,
              stripped.allSatisfy(\.isHexDigit),
              let value = UInt32(stripped, radix: 16)
        else {
            return nil
        }
        return value
    }

    // MARK: - Typography, Shape & Motion (PRD Section 9.2)

    public enum Typography {
        public static let rowText: Font = .system(size: 13)
        public static let metadata: Font = .system(size: 11)
        public static let search: Font = .system(size: 15)
        public static let title: Font = .system(size: 16, weight: .semibold)
        public static let code: Font = .system(size: 13, design: .monospaced)
    }

    public enum Radius {
        public static let panel: CGFloat = 18
        public static let card: CGFloat = 10
        public static let button: CGFloat = 8
    }

    public enum Spacing {
        public static let xxs: CGFloat = 4
        public static let xs: CGFloat = 8
        public static let sm: CGFloat = 12
        public static let md: CGFloat = 16
        public static let lg: CGFloat = 24
    }

    public enum Layout {
        public static let rowHeight: CGFloat = 44
        public static let compactRowHeight: CGFloat = 32
        public static let listPanelWidth: CGFloat = 460
        public static let listPanelHeight: CGFloat = 580
        public static let cardWidth: CGFloat = 180
    }

    public static func motionDuration(reduceMotion: Bool, openWithoutAnimation: Bool = false) -> Double {
        (reduceMotion || openWithoutAnimation) ? 0 : 0.12
    }
}
