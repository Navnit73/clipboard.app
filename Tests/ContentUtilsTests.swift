import Foundation
import ClipDockCore

enum ContentUtilsTests: TestSuite {
    static let suiteName = "ContentUtils"

    static var tests: [TestCase] {
        [
            TestCase(name: "sha256 matches standard digest for UTF-8 text", body: sha256MatchesStandardDigest),
            TestCase(name: "sha256 on raw Data matches text hash", body: sha256MatchesForData),
            TestCase(name: "truncate respects UTF-8 byte cap without splitting characters", body: truncateRespectsUTF8ByteCapWithoutSplittingCharacters),
            TestCase(name: "preview collapses whitespace and truncates", body: previewCollapsesWhitespaceAndTruncates),
            TestCase(name: "preview handles 1 MB input within milliseconds", body: previewHandlesLargeInputFast),
        ]
    }

    static func sha256MatchesStandardDigest() throws {
        let digest = ContentUtils.sha256("hello")
        try expectEqual(digest, "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824")
    }

    static func sha256MatchesForData() throws {
        let data = Data("clipdock".utf8)
        try expectEqual(ContentUtils.sha256(data), ContentUtils.sha256("clipdock"))
    }

    static func truncateRespectsUTF8ByteCapWithoutSplittingCharacters() throws {
        // Each grinning face emoji is 4 UTF-8 bytes; 3 emojis = 12 bytes.
        // Capping at 10 bytes must keep 2 emojis (8 bytes), not corrupt the 3rd.
        let emojis = "😀😀😀"
        let truncated = ContentUtils.truncateUTF8(emojis, maxBytes: 10)
        try expectEqual(truncated, "😀😀")
        try expectEqual(truncated.utf8.count, 8)

        let large = String(repeating: "a", count: ContentUtils.maxTextBytes + 512)
        let capped = ContentUtils.truncateUTF8(large)
        try expectEqual(capped.utf8.count, ContentUtils.maxTextBytes)
    }

    static func previewCollapsesWhitespaceAndTruncates() throws {
        let raw = "  hello\n\tworld   from\nClipDock  "
        try expectEqual(ContentUtils.makePreview(from: raw, maxLength: 100), "hello world from ClipDock")

        let long = String(repeating: "x", count: 250)
        let shortened = ContentUtils.makePreview(from: long, maxLength: 20)
        try expectEqual(shortened.count, 20)
        try expect(shortened.hasSuffix("…"), "Expected ellipsis suffix")
    }

    static func previewHandlesLargeInputFast() throws {
        let huge = String(repeating: "word ", count: 200_000) // 1,000,000 bytes
        let start = ContinuousClock.now
        let preview = ContentUtils.makePreview(from: huge, maxLength: 40)
        let elapsed = ContinuousClock.now - start

        try expectEqual(preview.count, 40)
        try expect(preview.hasPrefix("word word word"))
        try expect(preview.hasSuffix("…"))
        try expect(elapsed < .milliseconds(50), "Preview of 1 MB took \(elapsed), expected < 50 ms")
    }
}
