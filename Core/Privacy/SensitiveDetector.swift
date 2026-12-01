import Foundation

public enum SensitiveKind: String, Codable, Equatable, Sendable {
    case creditCard
    case governmentID
    case apiKey
    case privateKey

    public var displayLabel: String {
        switch self {
        case .creditCard: "Payment card"
        case .governmentID: "ID number"
        case .apiKey: "API key or token"
        case .privateKey: "Private key"
        }
    }
}

public enum SensitiveDetector {
    private static let privateKeyMarkers = [
        "-----BEGIN PRIVATE KEY-----",
        "-----BEGIN RSA PRIVATE KEY-----",
        "-----BEGIN EC PRIVATE KEY-----",
        "-----BEGIN OPENSSH PRIVATE KEY-----",
        "-----BEGIN DSA PRIVATE KEY-----",
        "-----BEGIN PGP PRIVATE KEY BLOCK-----",
    ]

    private static let apiKeyPatterns: [String] = [
        #"\bsk-(?:proj-|ant-|live-|test-)?[A-Za-z0-9_\-]{16,}\b"#,
        #"\b(?:rk|pk)_(?:live|test)_[A-Za-z0-9]{16,}\b"#,
        #"\b(?:ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{20,}\b"#,
        #"\bgithub_pat_[A-Za-z0-9_]{20,}\b"#,
        #"\bglpat-[A-Za-z0-9_\-]{20,}\b"#,
        #"\bAKIA[0-9A-Z]{16}\b"#,
        #"\bAIza[0-9A-Za-z_\-]{35}\b"#,
        #"\bxox[baprs]-[A-Za-z0-9\-]{10,}\b"#,
        #"\bnpm_[A-Za-z0-9]{20,}\b"#,
        #"\beyJ[A-Za-z0-9_\-]{10,}\.eyJ[A-Za-z0-9_\-]{10,}\.[A-Za-z0-9_\-]{10,}\b"#,
        #"(?i)\bBearer\s+[A-Za-z0-9\._\-]{24,}\b"#,
    ]

    // US SSN (excluding invalid 000, 666, 900-999 area numbers), Indian PAN, standalone 12-digit spaced ID
    private static let govIDPatterns: [String] = [
        #"(?<![\d-])(?!000|666|9\d\d)\d{3}-(?!00)\d{2}-(?!0000)\d{4}(?![\d-])"#,
        #"\b[A-Z]{5}[0-9]{4}[A-Z]\b"#,
        #"(?<![\d\s-])[2-9]\d{3}\s\d{4}\s\d{4}(?![\s-]?\d)"#,
    ]

    private static let cardCandidateRegex = try! NSRegularExpression(pattern: #"(?<!\d)(?:\d[ -]?){13,19}(?!\d)"#)
    private static let compiledAPIKeyRegexes = apiKeyPatterns.compactMap { try? NSRegularExpression(pattern: $0) }
    private static let compiledGovIDRegexes = govIDPatterns.compactMap { try? NSRegularExpression(pattern: $0) }

    public static func detect(_ text: String) -> SensitiveKind? {
        guard !text.isEmpty else { return nil }
        // Bound regex scan for very large texts to stay well under 5 ms.
        let sample = text.count > 16_384 ? String(text.prefix(16_384)) : text

        if privateKeyMarkers.contains(where: { sample.contains($0) }) {
            return .privateKey
        }

        let nsRange = NSRange(sample.startIndex..<sample.endIndex, in: sample)

        for regex in compiledAPIKeyRegexes where regex.firstMatch(in: sample, range: nsRange) != nil {
            return .apiKey
        }

        if containsValidLuhnCard(in: sample, range: nsRange) {
            return .creditCard
        }

        for regex in compiledGovIDRegexes where regex.firstMatch(in: sample, range: nsRange) != nil {
            return .governmentID
        }

        return nil
    }

    public static func mask(_ text: String, kind: SensitiveKind? = nil) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch kind {
        case .creditCard:
            let digits = trimmed.filter(\.isNumber)
            let last4 = digits.suffix(4)
            return last4.isEmpty ? "•••• •••• •••• ••••" : "•••• •••• •••• \(last4)"
        case .privateKey:
            return "•••• Private Key (masked)"
        case .apiKey:
            let prefix = String(trimmed.prefix(3))
            let suffix = String(trimmed.suffix(4))
            guard trimmed.count > 10 else { return "••••••••" }
            return "\(prefix)••••••\(suffix)"
        case .governmentID:
            let suffix = String(trimmed.suffix(4))
            return suffix.isEmpty ? "••••••" : "•••-••-\(suffix)"
        case nil:
            return "•••••••• (Sensitive)"
        }
    }

    public static func passesLuhn(_ digits: String) -> Bool {
        guard digits.count >= 13, digits.count <= 19 else { return false }
        var sum = 0
        var shouldDouble = false
        for ch in digits.reversed() {
            guard let digit = ch.wholeNumberValue else { return false }
            if shouldDouble {
                let doubled = digit * 2
                sum += doubled > 9 ? doubled - 9 : doubled
            } else {
                sum += digit
            }
            shouldDouble.toggle()
        }
        return sum > 0 && sum % 10 == 0
    }

    private static func containsValidLuhnCard(in text: String, range: NSRange) -> Bool {
        let matches = cardCandidateRegex.matches(in: text, range: range)
        for match in matches {
            guard let swiftRange = Range(match.range, in: text) else { continue }
            let digits = text[swiftRange].filter(\.isNumber)
            if passesLuhn(digits) {
                return true
            }
        }
        return false
    }
}
