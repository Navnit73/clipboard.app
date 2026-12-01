import Foundation

public enum ContentTypeDetector {
    private static let hexColorRegex = try! NSRegularExpression(pattern: #"^#(?:[0-9A-Fa-f]{3}|[0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$"#)
    private static let funcColorRegex = try! NSRegularExpression(pattern: #"^(?:rgba?|hsla?)\(\s*[\d\.%]+(?:\s*,\s*[\d\.%]+){2,3}\s*\)$"#, options: [.caseInsensitive])

    private static let codeKeywords: [String] = [
        "func ", "class ", "struct ", "enum ", "protocol ", "import ",
        "def ", "return ", "const ", "let ", "var ", "function ",
        "async ", "await ", "SELECT ", "INSERT ", "UPDATE ", "CREATE TABLE",
        "#!/", "package ", "public ", "private ", "export ",
    ]

    public static func detect(
        text: String?,
        hasRichData: Bool,
        hasImage: Bool,
        hasFiles: Bool
    ) -> ClipItemType {
        if hasImage { return .image }
        if hasFiles { return .file }

        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if trimmed.isEmpty {
            return hasRichData ? .richText : .text
        }

        if isColor(trimmed) { return .color }
        if isSingleLink(trimmed) { return .link }
        if looksLikeCode(trimmed) { return .code }
        if hasRichData { return .richText }
        return .text
    }

    public static func isColor(_ text: String) -> Bool {
        guard text.count <= 40 else { return false }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return hexColorRegex.firstMatch(in: text, range: range) != nil
            || funcColorRegex.firstMatch(in: text, range: range) != nil
    }

    public static func isSingleLink(_ text: String) -> Bool {
        guard !text.contains(where: \.isWhitespace),
              let url = URL(string: text),
              let scheme = url.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              let host = url.host,
              !host.isEmpty
        else {
            return false
        }
        return true
    }

    public static func looksLikeCode(_ text: String) -> Bool {
        let sample = text.count > 4096 ? String(text.prefix(4096)) : text
        let trimmed = sample.trimmingCharacters(in: .whitespacesAndNewlines)

        // JSON object/array check
        if (trimmed.hasPrefix("{") && trimmed.hasSuffix("}")) || (trimmed.hasPrefix("[") && trimmed.hasSuffix("]")) {
            if let data = trimmed.data(using: .utf8),
               (try? JSONSerialization.jsonObject(with: data)) != nil {
                return true
            }
        }

        // Score structural + keyword indicators so normal prose isn't misclassified as code
        var score = 0
        if codeKeywords.contains(where: { sample.contains($0) }) { score += 2 }
        if sample.contains("{\n") || sample.contains("() {") || sample.contains("=>") { score += 2 }
        if sample.contains(";\n") || sample.contains(");") { score += 1 }
        if sample.contains("```") || (trimmed.hasPrefix("<") && trimmed.hasSuffix(">") && sample.contains("</")) { score += 2 }
        return score >= 2
    }
}
