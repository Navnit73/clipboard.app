import Foundation
import ClipDockCore
import ClipDockUI

enum ThemeTests: TestSuite {
    static let suiteName = "Theme"

    static var tests: [TestCase] {
        [
            TestCase(name: "every ClipItemType has non-empty label and SF Symbol", body: everyClipItemTypeHasLabelAndSymbol),
            TestCase(name: "hex string parser handles #RRGGBB, RRGGBB, and rejects invalid strings", body: hexStringParserHandlesValidAndInvalid),
            TestCase(name: "pinboard palette exposes 8 valid hex colors", body: pinboardPaletteHasEightValidHexColors),
            TestCase(name: "clip row formatting: short ages and file titles", body: clipFormatting),
            TestCase(name: "motion duration disables animation under Reduce Motion", body: motionDurationRespectsReduceMotion),
        ]
    }

    static func everyClipItemTypeHasLabelAndSymbol() throws {
        for type in ClipItemType.allCases {
            let tag = Theme.tag(for: type)
            try expect(!tag.label.isEmpty, "Missing label for \(type)")
            try expect(!tag.symbolName.isEmpty, "Missing SF Symbol for \(type)")
        }
    }

    static func hexStringParserHandlesValidAndInvalid() throws {
        try expectEqual(Theme.parseHex("#3B6CF6"), 0x3B6CF6)
        try expectEqual(Theme.parseHex("1f9d6b"), 0x1F9D6B)
        try expectEqual(Theme.parseHex("#FFF"), nil)
        try expectEqual(Theme.parseHex("not-a-color"), nil)
    }

    static func pinboardPaletteHasEightValidHexColors() throws {
        try expectEqual(Theme.pinboardHexColors.count, 8)
        for hex in Theme.pinboardHexColors {
            try expect(Theme.parseHex(hex) != nil, "Invalid pinboard hex color: \(hex)")
        }
    }

    static func motionDurationRespectsReduceMotion() throws {
        try expectEqual(Theme.motionDuration(reduceMotion: true), 0)
        try expectEqual(Theme.motionDuration(reduceMotion: false), 0.12)
        try expectEqual(Theme.motionDuration(reduceMotion: false, openWithoutAnimation: true), 0)
    }

    static func clipFormatting() throws {
        let now = Date()
        try expectEqual(ClipFormat.shortAge(now.addingTimeInterval(-59), now: now), "now")
        try expectEqual(ClipFormat.shortAge(now.addingTimeInterval(-60), now: now), "1m")
        try expectEqual(ClipFormat.shortAge(now.addingTimeInterval(-3600), now: now), "1h")
        try expectEqual(ClipFormat.shortAge(now.addingTimeInterval(-90_000), now: now), "Yesterday")
        try expectEqual(ClipFormat.shortAge(now.addingTimeInterval(-3 * 86_400), now: now), "3d")

        let one = ClipItem(type: .file, contentText: "/a/b/report.xlsx", preview: "/a/b/report.xlsx", contentHash: "h")
        let two = ClipItem(type: .file, contentText: "/a/b/report.xlsx\n/c/d.txt", preview: "x", contentHash: "h")
        let empty = ClipItem(type: .file, contentText: "", preview: "fallback", contentHash: "h")
        try expectEqual(ClipFormat.title(for: one), "report.xlsx")
        try expectEqual(ClipFormat.title(for: two), "report.xlsx +1 more")
        try expectEqual(ClipFormat.title(for: empty), "fallback")
    }
}
