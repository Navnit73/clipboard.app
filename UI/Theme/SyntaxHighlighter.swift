import SwiftUI

/// Fast, zero-dependency syntax highlighter for code and JSON previews.
public enum SyntaxHighlighter {
    private static let keywordRegex = try! NSRegularExpression(
        pattern: #"\b(?:func|let|var|struct|class|enum|protocol|import|return|if|else|guard|for|while|switch|case|default|async|await|try|catch|throw|public|private|static|const|function|export|from|def|true|false|null|nil|SELECT|FROM|WHERE|INSERT|UPDATE|DELETE|CREATE|TABLE)\b"#
    )
    private static let stringRegex = try! NSRegularExpression(pattern: #""(?:\\.|[^"\\])*""#)
    private static let numberRegex = try! NSRegularExpression(pattern: #"\b\d+(?:\.\d+)?\b"#)
    private static let commentRegex = try! NSRegularExpression(pattern: #"//[^\n]*|#[^\n]*|/\*[\s\S]*?\*/"#)

    public static func highlight(_ code: String) -> AttributedString {
        let sample = code.count > 8192 ? String(code.prefix(8192)) : code
        var attributed = AttributedString(sample)
        attributed.font = Theme.Typography.code
        attributed.foregroundColor = Theme.textPrimary

        let nsRange = NSRange(sample.startIndex..<sample.endIndex, in: sample)

        apply(regex: keywordRegex, color: Theme.accent, in: sample, range: nsRange, to: &attributed)
        apply(regex: numberRegex, color: Color(light: Color(hex: 0x8B5CF6), dark: Color(hex: 0xB39DFF)), in: sample, range: nsRange, to: &attributed)
        apply(regex: stringRegex, color: Color(light: Color(hex: 0x1F9D6B), dark: Color(hex: 0x3DD598)), in: sample, range: nsRange, to: &attributed)
        apply(regex: commentRegex, color: Theme.textTertiary, in: sample, range: nsRange, to: &attributed)

        return attributed
    }

    private static func apply(
        regex: NSRegularExpression,
        color: Color,
        in source: String,
        range: NSRange,
        to attributed: inout AttributedString
    ) {
        for match in regex.matches(in: source, range: range) {
            guard let swiftRange = Range(match.range, in: source),
                  let attrRange = Range(swiftRange, in: attributed)
            else { continue }
            attributed[attrRange].foregroundColor = color
        }
    }
}
