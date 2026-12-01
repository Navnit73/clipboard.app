import Foundation

public enum SmartAction: String, CaseIterable, Identifiable, Equatable, Sendable {
    case formatJSON
    case minifyJSON
    case cleanTrackingURL
    case extractLinks
    case base64Encode
    case base64Decode
    case urlEncode
    case urlDecode
    case uppercase
    case lowercase
    case titleCase
    case trimWhitespace
    case sortLines
    case dedupeLines
    case stripHTML

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .formatJSON: "Format JSON"
        case .minifyJSON: "Minify JSON"
        case .cleanTrackingURL: "Clean Tracking Parameters"
        case .extractLinks: "Extract Links"
        case .base64Encode: "Base64 Encode"
        case .base64Decode: "Base64 Decode"
        case .urlEncode: "URL Encode"
        case .urlDecode: "URL Decode"
        case .uppercase: "UPPERCASE"
        case .lowercase: "lowercase"
        case .titleCase: "Title Case"
        case .trimWhitespace: "Trim Whitespace"
        case .sortLines: "Sort Lines"
        case .dedupeLines: "Deduplicate Lines"
        case .stripHTML: "Strip HTML Tags"
        }
    }

    public var symbolName: String {
        switch self {
        case .formatJSON: "curlybraces"
        case .minifyJSON: "arrow.right.and.line.vertical.and.arrow.left"
        case .cleanTrackingURL: "sparkles"
        case .extractLinks: "link"
        case .base64Encode, .base64Decode: "lock.rotation"
        case .urlEncode, .urlDecode: "percent"
        case .uppercase, .lowercase, .titleCase: "textformat"
        case .trimWhitespace: "scissors"
        case .sortLines: "arrow.up.arrow.down"
        case .dedupeLines: "line.3.horizontal.decrease"
        case .stripHTML: "chevron.left.forwardslash.chevron.right"
        }
    }
}

public struct DetectedEntities: Equatable, Sendable {
    public let emails: [String]
    public let phones: [String]

    public init(emails: [String] = [], phones: [String] = []) {
        self.emails = emails
        self.phones = phones
    }

    public var isEmpty: Bool { emails.isEmpty && phones.isEmpty }
}

public enum SmartEntities {
    private static let emailRegex = try! NSRegularExpression(pattern: #"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}"#)
    private static let phoneRegex = try! NSRegularExpression(pattern: #"(?<!\d)(?:\+?\d{1,3}[\s.\-]?)?(?:\(\d{2,4}\)|\d{2,4})[\s.\-]?\d{3,4}[\s.\-]?\d{3,4}(?!\d)"#)

    public static func detect(in text: String) -> DetectedEntities {
        let sample = text.count > 8192 ? String(text.prefix(8192)) : text
        let range = NSRange(sample.startIndex..<sample.endIndex, in: sample)

        let emails = uniqueMatches(regex: emailRegex, in: sample, range: range)
        let phones = uniqueMatches(regex: phoneRegex, in: sample, range: range).filter { candidate in
            let digits = candidate.filter(\.isNumber)
            // Exclude ISO dates (YYYY-MM-DD) and card-length numbers (16+)
            if candidate.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil { return false }
            return digits.count >= 7 && digits.count <= 15
        }
        return DetectedEntities(emails: emails, phones: phones)
    }

    private static func uniqueMatches(regex: NSRegularExpression, in text: String, range: NSRange) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for m in regex.matches(in: text, range: range) {
            if let r = Range(m.range, in: text) {
                let value = String(text[r]).trimmingCharacters(in: .whitespacesAndNewlines)
                if seen.insert(value).inserted { out.append(value) }
            }
        }
        return out
    }
}

public enum SmartActions {
    private static let trackingParams: Set<String> = [
        "fbclid", "gclid", "dclid", "msclkid", "yclid", "igshid", "mc_cid", "mc_eid",
        "si", "ref_src", "ref_url", "_hsenc", "_hsmi", "mkt_tok", "vero_id", "spm",
        "utm_source", "utm_medium", "utm_campaign", "utm_term", "utm_content", "utm_id",
        "ref", "source", "s", "t",
    ]

    private static let linkRegex = try! NSRegularExpression(pattern: #"https?://[^\s<>\"'\)\]]+"#, options: [.caseInsensitive])
    private static let htmlTagRegex = try! NSRegularExpression(pattern: #"<[A-Za-z][^>]*>.*</[A-Za-z][^>]*>|<[A-Za-z][^>]*/>"#, options: [.dotMatchesLineSeparators])
    private static let percentEncodedRegex = try! NSRegularExpression(pattern: #"%[0-9A-Fa-f]{2}"#)

    /// Returns only the actions valid and meaningful for this clip item.
    public static func availableActions(for item: ClipItem) -> [SmartAction] {
        guard item.type != .image, item.type != .file,
              let text = item.contentText, !text.isEmpty
        else {
            return []
        }

        var actions: [SmartAction] = []
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        if isValidJSON(trimmed) {
            actions.append(.formatJSON)
            actions.append(.minifyJSON)
        }

        if let cleaned = cleanTrackingURL(trimmed), cleaned != trimmed {
            actions.append(.cleanTrackingURL)
        }

        let links = extractLinksList(from: text)
        if !links.isEmpty && !(links.count == 1 && links[0] == trimmed) {
            actions.append(.extractLinks)
        }

        if containsHTML(text) {
            actions.append(.stripHTML)
        }

        if decodeBase64(trimmed) != nil {
            actions.append(.base64Decode)
        }

        if containsPercentEncoding(text), let dec = text.removingPercentEncoding, dec != text {
            actions.append(.urlDecode)
        }

        if text.contains("\n") {
            actions.append(.sortLines)
            actions.append(.dedupeLines)
        }

        if trimmed != text {
            actions.append(.trimWhitespace)
        }

        // Always-useful text transforms
        actions.append(contentsOf: [.uppercase, .lowercase, .titleCase, .base64Encode, .urlEncode])
        return actions
    }

    public static func apply(_ action: SmartAction, to text: String) -> String? {
        switch action {
        case .formatJSON:
            return transformJSON(text, pretty: true)
        case .minifyJSON:
            return transformJSON(text, pretty: false)
        case .cleanTrackingURL:
            return cleanTrackingURL(text.trimmingCharacters(in: .whitespacesAndNewlines))
        case .extractLinks:
            let links = extractLinksList(from: text)
            return links.isEmpty ? nil : links.joined(separator: "\n")
        case .base64Encode:
            return Data(text.utf8).base64EncodedString()
        case .base64Decode:
            return decodeBase64(text.trimmingCharacters(in: .whitespacesAndNewlines))
        case .urlEncode:
            var allowed = CharacterSet.alphanumerics
            allowed.insert(charactersIn: "-._~")
            return text.addingPercentEncoding(withAllowedCharacters: allowed)
        case .urlDecode:
            return text.removingPercentEncoding
        case .uppercase:
            return text.uppercased()
        case .lowercase:
            return text.lowercased()
        case .titleCase:
            return text.capitalized
        case .trimWhitespace:
            return text.trimmingCharacters(in: .whitespacesAndNewlines)
        case .sortLines:
            let lines = text.components(separatedBy: .newlines)
            return lines.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }.joined(separator: "\n")
        case .dedupeLines:
            var seen = Set<String>()
            let unique = text.components(separatedBy: .newlines).filter { seen.insert($0).inserted }
            return unique.joined(separator: "\n")
        case .stripHTML:
            let stripped = text.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
            return stripped
                .replacingOccurrences(of: "&amp;", with: "&")
                .replacingOccurrences(of: "&lt;", with: "<")
                .replacingOccurrences(of: "&gt;", with: ">")
                .replacingOccurrences(of: "&quot;", with: "\"")
                .replacingOccurrences(of: "&#39;", with: "'")
                .replacingOccurrences(of: "&nbsp;", with: " ")
        }
    }

    private static func isValidJSON(_ trimmed: String) -> Bool {
        guard (trimmed.hasPrefix("{") && trimmed.hasSuffix("}")) || (trimmed.hasPrefix("[") && trimmed.hasSuffix("]")),
              let data = trimmed.data(using: .utf8)
        else { return false }
        return (try? JSONSerialization.jsonObject(with: data)) != nil
    }

    private static func transformJSON(_ text: String, pretty: Bool) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = trimmed.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data)
        else { return nil }
        let opts: JSONSerialization.WritingOptions = pretty
            ? [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            : [.sortedKeys, .withoutEscapingSlashes]
        guard let out = try? JSONSerialization.data(withJSONObject: obj, options: opts) else { return nil }
        return String(data: out, encoding: .utf8)
    }

    private static func cleanTrackingURL(_ raw: String) -> String? {
        guard !raw.contains(where: \.isWhitespace),
              var comps = URLComponents(string: raw),
              let scheme = comps.scheme?.lowercased(), (scheme == "http" || scheme == "https"),
              let items = comps.queryItems, !items.isEmpty
        else { return nil }

        let kept = items.filter { item in
            let lower = item.name.lowercased()
            return !lower.hasPrefix("utm_") && !trackingParams.contains(lower)
        }
        guard kept.count < items.count else { return nil }
        comps.queryItems = kept.isEmpty ? nil : kept
        return comps.string
    }

    private static func extractLinksList(from text: String) -> [String] {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        var seen = Set<String>()
        var out: [String] = []
        for match in linkRegex.matches(in: text, range: range) {
            if let r = Range(match.range, in: text) {
                let link = String(text[r]).trimmingCharacters(in: CharacterSet(charactersIn: ".,;:"))
                if seen.insert(link).inserted { out.append(link) }
            }
        }
        return out
    }

    private static func decodeBase64(_ trimmed: String) -> String? {
        let compact = trimmed.filter { !$0.isWhitespace }
        guard compact.count >= 8, compact.count % 4 == 0 else { return nil }
        let validChars = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=")
        guard compact.unicodeScalars.allSatisfy(validChars.contains),
              let data = Data(base64Encoded: compact),
              !data.isEmpty,
              let decoded = String(data: data, encoding: .utf8)
        else { return nil }
        // Require mostly printable characters to avoid false-positive English words.
        let printableCount = decoded.unicodeScalars.filter { $0.value >= 0x20 || $0 == "\n" || $0 == "\t" || $0 == "\r" }.count
        guard printableCount * 10 >= decoded.unicodeScalars.count * 9 else { return nil }
        return decoded
    }

    private static func containsHTML(_ text: String) -> Bool {
        let sample = text.count > 4096 ? String(text.prefix(4096)) : text
        let range = NSRange(sample.startIndex..<sample.endIndex, in: sample)
        return htmlTagRegex.firstMatch(in: sample, range: range) != nil
    }

    private static func containsPercentEncoding(_ text: String) -> Bool {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return percentEncodedRegex.firstMatch(in: text, range: range) != nil
    }
}
