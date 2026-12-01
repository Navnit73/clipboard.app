import Foundation
import ClipDockCore

enum SmartFeaturesTests: TestSuite {
    static let suiteName = "v1.1 Smart Actions, Calculator, Entities & IDE Anchor"

    static var tests: [TestCase] {
        [
            TestCase(name: "smart actions only expose actions valid for the item's content", body: availableActionsMatchContentType),
            TestCase(name: "JSON format and minify transform valid JSON cleanly", body: jsonFormatAndMinify),
            TestCase(name: "Base64 and URL encode/decode round-trip cleanly", body: base64AndURLTransforms),
            TestCase(name: "case, trim, sort, dedupe, strip HTML, and extract links work accurately", body: textAndLineTransforms),
            TestCase(name: "URL cleaner strips tracking params while keeping real query params", body: urlTrackingCleaner),
            TestCase(name: "instant calculator evaluates math safely and ignores plain numbers or bad syntax", body: instantCalculatorSafetyAndAccuracy),
            TestCase(name: "smart entities extract emails and phone numbers", body: smartEntityDetection),
            TestCase(name: "IDE source anchor extracts file paths and line numbers from IDE window titles", body: ideSourceAnchorExtraction),
            TestCase(name: "CSS color parser resolves hex, rgb, and hsl colors", body: cssColorParsing),
        ]
    }

    static func availableActionsMatchContentType() throws {
        let jsonItem = ClipItem(type: .code, contentText: #"{"b":1,"a":2}"#, preview: "json", contentHash: "j1")
        let jsonActions = SmartActions.availableActions(for: jsonItem)
        try expect(jsonActions.contains(.formatJSON), "Valid JSON must offer formatJSON")
        try expect(jsonActions.contains(.minifyJSON), "Valid JSON must offer minifyJSON")
        try expect(!jsonActions.contains(.cleanTrackingURL), "JSON must not offer cleanTrackingURL")

        let plainItem = ClipItem(type: .text, contentText: "hello world", preview: "hello world", contentHash: "p1")
        let plainActions = SmartActions.availableActions(for: plainItem)
        try expect(!plainActions.contains(.formatJSON), "Plain text must not offer formatJSON")
        try expect(!plainActions.contains(.stripHTML), "Plain text without HTML must not offer stripHTML")
        try expect(!plainActions.contains(.sortLines), "Single-line text must not offer sortLines")
        try expect(plainActions.contains(.uppercase))

        let trackingURL = ClipItem(
            type: .link,
            contentText: "https://example.com/item?id=42&utm_source=twitter&fbclid=xyz",
            preview: "url",
            contentHash: "u1"
        )
        let urlActions = SmartActions.availableActions(for: trackingURL)
        try expect(urlActions.contains(.cleanTrackingURL), "Tracking URL must offer cleanTrackingURL")
    }

    static func jsonFormatAndMinify() throws {
        let raw = #"{"b":1,"a":[true,2]}"#
        let formatted = try expectNonNil(SmartActions.apply(.formatJSON, to: raw))
        try expect(formatted.contains("\n"), "Formatted JSON should be multi-line")
        try expect(formatted.contains("\"a\""))

        let minified = try expectNonNil(SmartActions.apply(.minifyJSON, to: formatted))
        try expect(!minified.contains("\n"), "Minified JSON should be single-line")
        try expect(minified.contains("\"a\":[true,2]"))
    }

    static func base64AndURLTransforms() throws {
        let encoded = try expectNonNil(SmartActions.apply(.base64Encode, to: "Hello ClipDock!"))
        try expectEqual(encoded, "SGVsbG8gQ2xpcERvY2sh")
        let decoded = try expectNonNil(SmartActions.apply(.base64Decode, to: encoded))
        try expectEqual(decoded, "Hello ClipDock!")

        let urlEnc = try expectNonNil(SmartActions.apply(.urlEncode, to: "hello world & more"))
        try expectEqual(urlEnc, "hello%20world%20%26%20more")
        let urlDec = try expectNonNil(SmartActions.apply(.urlDecode, to: urlEnc))
        try expectEqual(urlDec, "hello world & more")
    }

    static func textAndLineTransforms() throws {
        try expectEqual(SmartActions.apply(.uppercase, to: "clipDock"), "CLIPDOCK")
        try expectEqual(SmartActions.apply(.lowercase, to: "ClipDock"), "clipdock")
        try expectEqual(SmartActions.apply(.titleCase, to: "hello clip dock"), "Hello Clip Dock")
        try expectEqual(SmartActions.apply(.trimWhitespace, to: "  hi \n "), "hi")
        try expectEqual(SmartActions.apply(.sortLines, to: "cherry\napple\nbanana"), "apple\nbanana\ncherry")
        try expectEqual(SmartActions.apply(.dedupeLines, to: "a\nb\na\nc\nb"), "a\nb\nc")
        try expectEqual(SmartActions.apply(.stripHTML, to: "<div>Hello <b>World</b> &amp; Co</div>"), "Hello World & Co")

        let extracted = SmartActions.apply(.extractLinks, to: "See https://apple.com and https://clipdock.app/docs plus https://apple.com again")
        try expectEqual(extracted, "https://apple.com\nhttps://clipdock.app/docs")
    }

    static func urlTrackingCleaner() throws {
        let dirty = "https://shop.example.com/product?id=99&utm_source=newsletter&utm_medium=email&fbclid=abc123&color=blue#reviews"
        let clean = try expectNonNil(SmartActions.apply(.cleanTrackingURL, to: dirty))
        try expect(clean.contains("id=99"), "Must preserve real query params")
        try expect(clean.contains("color=blue"), "Must preserve real query params")
        try expect(clean.contains("#reviews"), "Must preserve URL fragment")
        try expect(!clean.contains("utm_source"), "Must strip utm_source")
        try expect(!clean.contains("fbclid"), "Must strip fbclid")

        // When ALL query params are tracking params, trailing '?' must be dropped too
        let onlyTracking = "https://example.com/post?utm_campaign=launch&gclid=999"
        try expectEqual(SmartActions.apply(.cleanTrackingURL, to: onlyTracking), "https://example.com/post")
    }

    static func instantCalculatorSafetyAndAccuracy() throws {
        try expectEqual(InstantCalculator.evaluate("2 + 2 * 3"), "8")
        try expectEqual(InstantCalculator.evaluate("(2 + 2) * 3"), "12")
        try expectEqual(InstantCalculator.evaluate("1,200 + 350.5"), "1550.5")
        try expectEqual(InstantCalculator.evaluate("2 ^ 10"), "1024")
        try expectEqual(InstantCalculator.evaluate("-5 + 12 / 4"), "-2")
        // Division by zero, plain single numbers, dates, and bad syntax must return nil without crashing
        try expectEqual(InstantCalculator.evaluate("10 / 0"), nil)
        try expectEqual(InstantCalculator.evaluate("2026"), nil)
        try expectEqual(InstantCalculator.evaluate("2026-12-01"), nil)
        try expectEqual(InstantCalculator.evaluate("1 + * (bad"), nil)
    }

    static func smartEntityDetection() throws {
        let sample = "Reach me at hello@clipdock.app or +1 (415) 555-0199 today."
        let entities = SmartEntities.detect(in: sample)
        try expectEqual(entities.emails, ["hello@clipdock.app"])
        try expectEqual(entities.phones.count, 1)
        try expect(entities.phones[0].contains("415"))
    }

    static func ideSourceAnchorExtraction() throws {
        try expectEqual(
            IDESourceAnchor.extract(bundleID: "com.microsoft.VSCode", windowTitle: "ClipStore.swift — clipboard"),
            "ClipStore.swift"
        )
        try expectEqual(
            IDESourceAnchor.extract(bundleID: "com.apple.dt.Xcode", windowTitle: "ClipDock — QuickPanelView.swift:128"),
            "QuickPanelView.swift:128"
        )
        try expectEqual(
            IDESourceAnchor.extract(bundleID: "com.apple.Safari", windowTitle: "GitHub — ClipDock"),
            nil
        )
    }

    static func cssColorParsing() throws {
        let rgb = try expectNonNil(ParsedColor.parse("rgb(59, 108, 246)"))
        try expectEqual(Int((rgb.red * 255).rounded()), 59)
        try expectEqual(Int((rgb.green * 255).rounded()), 108)
        try expectEqual(Int((rgb.blue * 255).rounded()), 246)

        let hex3 = try expectNonNil(ParsedColor.parse("#F0A"))
        try expectEqual(Int((hex3.red * 255).rounded()), 255)
        try expectEqual(Int((hex3.green * 255).rounded()), 0)
        try expectEqual(Int((hex3.blue * 255).rounded()), 170)

        let hsl = try expectNonNil(ParsedColor.parse("hsl(0, 100%, 50%)"))
        try expectEqual(Int((hsl.red * 255).rounded()), 255)
        try expectEqual(Int((hsl.green * 255).rounded()), 0)
        try expectEqual(Int((hsl.blue * 255).rounded()), 0)
    }

    private static func expectNonNil<T>(_ value: T?, file: String = #filePath, line: UInt = #line) throws -> T {
        guard let value else {
            throw TestFailure(message: "Expected non-nil value", file: file, line: line)
        }
        return value
    }
}
