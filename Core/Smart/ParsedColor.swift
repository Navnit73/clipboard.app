import Foundation

/// Parses CSS hex (#RGB, #RRGGBB, #RRGGBBAA), rgb/rgba, and hsl/hsla strings into sRGB 0...1 components.
public struct ParsedColor: Equatable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = min(max(red, 0), 1)
        self.green = min(max(green, 0), 1)
        self.blue = min(max(blue, 0), 1)
        self.alpha = min(max(alpha, 0), 1)
    }

    public var hexString: String {
        String(
            format: "#%02X%02X%02X",
            Int((red * 255).rounded()),
            Int((green * 255).rounded()),
            Int((blue * 255).rounded())
        )
    }

    public static func parse(_ raw: String) -> ParsedColor? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("#") {
            return parseHex(String(trimmed.dropFirst()))
        }
        let lower = trimmed.lowercased()
        if lower.hasPrefix("rgb(") || lower.hasPrefix("rgba(") {
            return parseRGB(lower)
        }
        if lower.hasPrefix("hsl(") || lower.hasPrefix("hsla(") {
            return parseHSL(lower)
        }
        return nil
    }

    private static func parseHex(_ hex: String) -> ParsedColor? {
        guard hex.allSatisfy(\.isHexDigit) else { return nil }
        let chars = Array(hex)
        switch chars.count {
        case 3:
            guard let r = Int(String([chars[0], chars[0]]), radix: 16),
                  let g = Int(String([chars[1], chars[1]]), radix: 16),
                  let b = Int(String([chars[2], chars[2]]), radix: 16) else { return nil }
            return ParsedColor(red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255)
        case 6:
            guard let val = UInt32(hex, radix: 16) else { return nil }
            return ParsedColor(
                red: Double((val >> 16) & 0xFF) / 255,
                green: Double((val >> 8) & 0xFF) / 255,
                blue: Double(val & 0xFF) / 255
            )
        case 8:
            guard let val = UInt32(hex, radix: 16) else { return nil }
            return ParsedColor(
                red: Double((val >> 24) & 0xFF) / 255,
                green: Double((val >> 16) & 0xFF) / 255,
                blue: Double((val >> 8) & 0xFF) / 255,
                alpha: Double(val & 0xFF) / 255
            )
        default:
            return nil
        }
    }

    private static func parseRGB(_ lower: String) -> ParsedColor? {
        guard let open = lower.firstIndex(of: "("), let close = lower.lastIndex(of: ")"), open < close else { return nil }
        let parts = lower[lower.index(after: open)..<close]
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 3 || parts.count == 4,
              let r = Double(parts[0]), let g = Double(parts[1]), let b = Double(parts[2])
        else { return nil }
        let a = parts.count == 4 ? (Double(parts[3]) ?? 1) : 1
        return ParsedColor(red: r / 255, green: g / 255, blue: b / 255, alpha: a)
    }

    private static func parseHSL(_ lower: String) -> ParsedColor? {
        guard let open = lower.firstIndex(of: "("), let close = lower.lastIndex(of: ")"), open < close else { return nil }
        let parts = lower[lower.index(after: open)..<close]
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " %")) }
        guard parts.count == 3 || parts.count == 4,
              let hDeg = Double(parts[0]), let sPct = Double(parts[1]), let lPct = Double(parts[2])
        else { return nil }
        let h = ((hDeg.truncatingRemainder(dividingBy: 360)) + 360).truncatingRemainder(dividingBy: 360) / 360.0
        let s = min(max(sPct / 100.0, 0), 1)
        let l = min(max(lPct / 100.0, 0), 1)
        let a = parts.count == 4 ? (Double(parts[3]) ?? 1) : 1

        if s == 0 { return ParsedColor(red: l, green: l, blue: l, alpha: a) }
        let q = l < 0.5 ? l * (1 + s) : l + s - l * s
        let p = 2 * l - q
        func hue2rgb(_ tRaw: Double) -> Double {
            var t = tRaw
            if t < 0 { t += 1 }
            if t > 1 { t -= 1 }
            if t < 1 / 6 { return p + (q - p) * 6 * t }
            if t < 1 / 2 { return q }
            if t < 2 / 3 { return p + (q - p) * (2 / 3 - t) * 6 }
            return p
        }
        return ParsedColor(red: hue2rgb(h + 1 / 3), green: hue2rgb(h), blue: hue2rgb(h - 1 / 3), alpha: a)
    }
}
