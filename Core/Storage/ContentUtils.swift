import CryptoKit
import Foundation

public enum ContentUtils {
    /// Maximum stored text payload (1 MB per PRD).
    public static let maxTextBytes = 1_048_576

    public static func sha256(_ text: String) -> String {
        sha256(Data(text.utf8))
    }

    public static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// Truncates a string to at most `maxBytes` of valid UTF-8 without splitting scalar boundaries.
    public static func truncateUTF8(_ text: String, maxBytes: Int = maxTextBytes) -> String {
        guard maxBytes > 0 else { return "" }
        let utf8 = text.utf8
        guard utf8.count > maxBytes else { return text }

        // Walk back from the byte limit until we land on a valid Unicode scalar boundary.
        var cut = utf8.index(utf8.startIndex, offsetBy: maxBytes)
        while cut > utf8.startIndex && cut.samePosition(in: text.unicodeScalars) == nil {
            cut = utf8.index(before: cut)
        }
        return String(text[..<cut])
    }

    /// Streams characters in O(maxLength) so 1 MB text never allocates a huge word array.
    public static func makePreview(from text: String, maxLength: Int = 160) -> String {
        guard maxLength > 0 else { return "" }
        if maxLength == 1 {
            return text.contains(where: { !$0.isWhitespace }) ? "…" : ""
        }

        var result = ""
        result.reserveCapacity(maxLength)
        var count = 0
        var pendingSpace = false

        for ch in text {
            if ch.isWhitespace {
                if count > 0 {
                    pendingSpace = true
                }
                continue
            }

            if pendingSpace {
                if count == maxLength {
                    return String(result.prefix(maxLength - 1)) + "…"
                }
                result.append(" ")
                count += 1
                pendingSpace = false
            }

            if count == maxLength {
                return String(result.prefix(maxLength - 1)) + "…"
            }
            result.append(ch)
            count += 1
        }
        return result
    }
}
