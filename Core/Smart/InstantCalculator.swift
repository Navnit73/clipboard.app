import Foundation

/// Safe, crash-free arithmetic evaluator (avoids NSExpression Objective-C exceptions).
public enum InstantCalculator {
    private static let isoDateRegex = try! NSRegularExpression(pattern: #"^\d{4}[-/]\d{1,2}[-/]\d{1,2}$"#)

    public static func evaluate(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 3, trimmed.count <= 120 else { return nil }
        let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        if isoDateRegex.firstMatch(in: trimmed, range: range) != nil {
            return nil
        }

        // Remove thousands commas between digits (e.g. 1,200 -> 1200)
        let normalized = trimmed.replacingOccurrences(of: #"(?<=\d),(?=\d{3}\b)"#, with: "", options: .regularExpression)
        var parser = Parser(input: normalized)
        guard let value = parser.parseExpression(),
              parser.isAtEnd,
              parser.operatorCount >= 1,
              value.isFinite
        else {
            return nil
        }
        return format(value)
    }

    private static func format(_ value: Double) -> String {
        if value == 0 { return "0" }
        let rounded = value.rounded()
        if abs(value - rounded) < 1e-9, abs(value) < 1e15 {
            return String(Int64(rounded))
        }
        return String(format: "%.6g", value)
    }

    private struct Parser {
        let chars: [Character]
        var pos: Int = 0
        var operatorCount: Int = 0

        init(input: String) {
            self.chars = Array(input)
        }

        var isAtEnd: Bool {
            var i = pos
            while i < chars.count && chars[i].isWhitespace { i += 1 }
            return i >= chars.count
        }

        mutating func skipSpaces() {
            while pos < chars.count && chars[pos].isWhitespace { pos += 1 }
        }

        mutating func parseExpression() -> Double? {
            guard var left = parseTerm() else { return nil }
            while true {
                skipSpaces()
                guard pos < chars.count else { break }
                let op = chars[pos]
                if op == "+" || op == "-" {
                    pos += 1
                    operatorCount += 1
                    guard let right = parseTerm() else { return nil }
                    left = (op == "+") ? (left + right) : (left - right)
                } else {
                    break
                }
            }
            return left
        }

        mutating func parseTerm() -> Double? {
            guard var left = parsePower() else { return nil }
            while true {
                skipSpaces()
                guard pos < chars.count else { break }
                let op = chars[pos]
                if op == "*" || op == "/" || op == "%" || op == "×" || op == "÷" {
                    pos += 1
                    operatorCount += 1
                    guard let right = parsePower() else { return nil }
                    switch op {
                    case "*", "×": left *= right
                    case "/", "÷":
                        guard right != 0 else { return nil }
                        left /= right
                    case "%":
                        guard right != 0 else { return nil }
                        left = left.truncatingRemainder(dividingBy: right)
                    default: break
                    }
                } else {
                    break
                }
            }
            return left
        }

        mutating func parsePower() -> Double? {
            guard let base = parseUnary() else { return nil }
            skipSpaces()
            if pos < chars.count && chars[pos] == "^" {
                pos += 1
                operatorCount += 1
                guard let exp = parsePower() else { return nil }
                return pow(base, exp)
            }
            return base
        }

        mutating func parseUnary() -> Double? {
            skipSpaces()
            guard pos < chars.count else { return nil }
            if chars[pos] == "-" {
                pos += 1
                guard let v = parseUnary() else { return nil }
                return -v
            }
            if chars[pos] == "+" {
                pos += 1
                return parseUnary()
            }
            return parsePrimary()
        }

        mutating func parsePrimary() -> Double? {
            skipSpaces()
            guard pos < chars.count else { return nil }
            if chars[pos] == "(" {
                pos += 1
                guard let value = parseExpression() else { return nil }
                skipSpaces()
                guard pos < chars.count && chars[pos] == ")" else { return nil }
                pos += 1
                return value
            }
            let start = pos
            var hasDot = false
            while pos < chars.count {
                let c = chars[pos]
                if c.isNumber {
                    pos += 1
                } else if c == "." && !hasDot {
                    hasDot = true
                    pos += 1
                } else {
                    break
                }
            }
            guard pos > start else { return nil }
            return Double(String(chars[start..<pos]))
        }
    }
}
