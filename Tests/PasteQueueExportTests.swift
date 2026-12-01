import Foundation
import SQLite3
import ClipDockCore

private final class InMemoryPasteDriver: PasteDriver, @unchecked Sendable {
    var writtenPlainText: String?
    var writtenRichData: Data?
    var writtenImagePath: String?
    var writtenFilePaths: [String] = []
    var simulatedPasteCalls: [Bool] = [] // pressReturn flag
    var accessibilityGranted: Bool

    init(accessibilityGranted: Bool = false) {
        self.accessibilityGranted = accessibilityGranted
    }

    func write(plainText: String?, richData: Data?, imageURL: URL?, filePaths: [String]) -> Int {
        self.writtenPlainText = plainText
        self.writtenRichData = richData
        self.writtenImagePath = imageURL?.lastPathComponent
        self.writtenFilePaths = filePaths
        return 42
    }

    func isAccessibilityGranted() -> Bool {
        accessibilityGranted
    }

    func simulateCommandV(pressReturn: Bool) {
        simulatedPasteCalls.append(pressReturn)
    }
}

enum PasteQueueExportTests: TestSuite {
    static let suiteName = "Paste, Queue, Storage Manager & Export/Import"

    static var tests: [TestCase] {
        [
            TestCase(name: "plain text converter strips RTF and HTML cleanly", body: plainTextConverterStripsRichMarkup),
            TestCase(name: "paste engine defaults to copy-only, enforces Accessibility for auto-paste, and supports plain-text + Paste+Enter", body: pasteEngineModesAndAccessibility),
            TestCase(name: "paste queue preserves FIFO order and splits text by newline or comma", body: pasteQueueOrderingAndSplitting),
            TestCase(name: "storage manager breakdown and delete by app/type/age exempts pinned items", body: storageManagerBreakdownAndDeletes),
            TestCase(name: "export excludes sensitive items unless confirmed and round-trips ClipDock JSON", body: exportSensitiveGuardAndJSONRoundTrip),
            TestCase(name: "CSV and plain-text export escape special characters properly", body: csvAndPlainTextExport),
            TestCase(name: "Maccy SQLite and Flycut plist importers read items without modifying original files", body: competitorImportersReadOnly),
        ]
    }

    private static func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ClipDockPQETests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func plainTextConverterStripsRichMarkup() throws {
        let rtf = Data(#"{\rtf1\ansi {\b Hello} world}"#.utf8)
        let rtfPlain = PlainTextConverter.convert(contentText: nil, richData: rtf)
        try expect(rtfPlain?.contains("Hello") == true && rtfPlain?.contains("world") == true, "RTF should convert to readable text, got \(String(describing: rtfPlain))")
        try expect(!(rtfPlain?.contains("\\rtf1") ?? true), "RTF control codes must be stripped")

        let html = Data("<p>Hello <b>ClipDock</b> &amp; friends</p>".utf8)
        let htmlPlain = PlainTextConverter.convert(contentText: nil, richData: html)
        try expect(htmlPlain?.contains("Hello") == true && htmlPlain?.contains("ClipDock") == true)
        try expect(!(htmlPlain?.contains("<b>") ?? true), "HTML tags must be stripped")
    }

    static func pasteEngineModesAndAccessibility() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        let richBlob = Data(#"{\rtf1\ansi Bold}"#.utf8)
        let item = try store.saveItem(ClipItem(
            type: .richText,
            contentText: "Bold",
            contentData: richBlob,
            preview: "Bold",
            contentHash: ContentUtils.sha256("Bold")
        ))

        // 1. Copy-only default
        let driver = InMemoryPasteDriver(accessibilityGranted: true)
        let engine = PasteEngine(store: store, driver: driver)
        var settings = AppSettings() // autoPaste == false
        let r1 = engine.paste(item, mode: .standard, settings: settings)
        try expectEqual(r1, .copiedOnly)
        try expectEqual(driver.writtenPlainText, "Bold")
        try expectEqual(driver.writtenRichData, richBlob)
        try expect(driver.simulatedPasteCalls.isEmpty, "Must not synthesize Cmd+V when autoPaste is off")

        // 2. Plain text mode strips rich data
        let r2 = engine.paste(item, mode: .plainText, settings: settings)
        try expectEqual(r2, .copiedOnly)
        try expectEqual(driver.writtenPlainText, "Bold")
        try expectEqual(driver.writtenRichData, nil)

        // 3. Auto-paste enabled but Accessibility missing
        settings.autoPaste = true
        driver.accessibilityGranted = false
        let r3 = engine.paste(item, mode: .standard, settings: settings)
        try expectEqual(r3, .copiedAccessibilityMissing)
        try expect(driver.simulatedPasteCalls.isEmpty)

        // 4. Auto-paste enabled with Accessibility + Paste+Enter
        driver.accessibilityGranted = true
        let r4 = engine.paste(item, mode: .pasteAndEnter, settings: settings)
        try expectEqual(r4, .pasted)
        try expectEqual(driver.simulatedPasteCalls, [true])
    }

    static func pasteQueueOrderingAndSplitting() throws {
        let queue = PasteQueue()
        try expectEqual(queue.isActive, false)
        queue.isActive = true

        queue.enqueue(text: "First")
        queue.enqueue(text: "Second")
        try expectEqual(queue.remainingCount, 2)
        try expectEqual(queue.peekNext()?.text, "First")

        try expectEqual(queue.dequeueNext()?.text, "First")
        try expectEqual(queue.dequeueNext()?.text, "Second")
        try expectEqual(queue.dequeueNext(), nil)

        let addedLines = queue.splitAndEnqueue("  one \n\n two \n three  ", delimiter: .newline)
        try expectEqual(addedLines, 3)
        try expectEqual(queue.dequeueNext()?.text, "one")
        try expectEqual(queue.dequeueNext()?.text, "two")
        try expectEqual(queue.dequeueNext()?.text, "three")

        let addedCSV = queue.splitAndEnqueue("alpha, beta, , gamma", delimiter: .comma)
        try expectEqual(addedCSV, 3)
        try expectEqual(queue.items.map(\.text), ["alpha", "beta", "gamma"])

        queue.clear()
        try expectEqual(queue.remainingCount, 0)
    }

    static func storageManagerBreakdownAndDeletes() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        let now = Date(timeIntervalSince1970: 1_700_864_000)
        let old = now.addingTimeInterval(-10 * 86_400)

        let safariPinned = try store.saveItem(ClipItem(
            type: .link, contentText: "https://keep.dev", preview: "keep",
            sourceAppBundleID: "com.apple.Safari", sourceAppName: "Safari",
            createdAt: old, lastUsedAt: old, isPinned: true, contentHash: "h1"
        ))
        _ = try store.saveItem(ClipItem(
            type: .link, contentText: "https://drop.dev", preview: "drop",
            sourceAppBundleID: "com.apple.Safari", sourceAppName: "Safari",
            createdAt: now, lastUsedAt: now, isPinned: false, contentHash: "h2"
        ))
        _ = try store.saveItem(ClipItem(
            type: .code, contentText: "let x = 1", preview: "let x = 1",
            sourceAppBundleID: "com.apple.dt.Xcode", sourceAppName: "Xcode",
            createdAt: old, lastUsedAt: old, isPinned: false, contentHash: "h3"
        ))

        let stats = try store.storageStats()
        try expectEqual(stats.totalItems, 3)
        try expectEqual(stats.byApp.count, 2)

        // Delete by app keeps pinned item
        let deletedApp = try store.deleteItems(sourceAppBundleID: "com.apple.Safari")
        try expectEqual(deletedApp, 1)
        try expect(try store.fetchItem(id: safariPinned.id) != nil)

        // Delete older than 5 days removes old unpinned Xcode item, keeps pinned Safari item
        let deletedAge = try store.deleteItems(olderThanDays: 5, now: now)
        try expectEqual(deletedAge, 1)
        try expectEqual(try store.itemCount(), 1)
    }

    static func exportSensitiveGuardAndJSONRoundTrip() throws {
        let dir1 = try makeTempDirectory()
        let dir2 = try makeTempDirectory()
        defer {
            try? FileManager.default.removeItem(at: dir1)
            try? FileManager.default.removeItem(at: dir2)
        }

        let sourceStore = try ClipStore(directory: dir1)
        let board = Pinboard(name: "Work", colorHex: "#3B6CF6", sortOrder: 0)
        try sourceStore.savePinboard(board)
        let snippet = Snippet(title: "Sig", body: "Best,\nNav", abbreviation: ";sig", pinboardID: board.id)
        try sourceStore.saveSnippet(snippet)

        _ = try sourceStore.saveItem(ClipItem(
            type: .text, contentText: "Public note", preview: "Public note",
            isPinned: true, pinboardID: board.id, isSensitive: false,
            contentHash: ContentUtils.sha256("Public note")
        ))
        _ = try sourceStore.saveItem(ClipItem(
            type: .text, contentText: "sk-proj-secret1234567890abcdef", preview: "sk-••••••cdef",
            isSensitive: true,
            contentHash: ContentUtils.sha256("sk-proj-secret1234567890abcdef")
        ))

        // Default export MUST exclude sensitive items
        let safeJSON = try ExportImportService.exportJSON(from: sourceStore, includeSensitive: false)
        let safeString = String(decoding: safeJSON, as: UTF8.self)
        try expect(!safeString.contains("sk-proj-secret"), "Default export must never leak sensitive items")

        let targetStore = try ClipStore(directory: dir2)
        let report = try ExportImportService.importClipDockJSON(safeJSON, into: targetStore)
        try expectEqual(report.importedItems, 1)
        try expectEqual(report.importedPinboards, 1)
        try expectEqual(report.importedSnippets, 1)
        try expectEqual(try targetStore.fetchPinboards().first?.name, "Work")
        try expectEqual(try targetStore.fetchSnippets().first?.abbreviation, ";sig")

        // Confirmed export includes sensitive item
        let fullJSON = try ExportImportService.exportJSON(from: sourceStore, includeSensitive: true)
        try expect(String(decoding: fullJSON, as: UTF8.self).contains("sk-proj-secret"))
    }

    static func csvAndPlainTextExport() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        _ = try store.saveItem(ClipItem(
            type: .text, contentText: "Hello, \"ClipDock\"\nLine 2", preview: "Hello, \"ClipDock\" Line 2",
            sourceAppName: "Notes", contentHash: "hcsv"
        ))

        let csv = try ExportImportService.exportCSV(from: store, includeSensitive: false)
        try expect(csv.contains("\"Hello, \"\"ClipDock\"\"\nLine 2\""), "CSV must quote and double-escape quotes")

        let txt = try ExportImportService.exportPlainText(from: store, includeSensitive: false)
        try expect(txt.contains("Hello, \"ClipDock\""))
    }

    static func competitorImportersReadOnly() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)

        // 1. Simulated Maccy SQLite DB
        let maccyURL = dir.appendingPathComponent("MaccyStorage.sqlite")
        var db: OpaquePointer?
        try expectEqual(sqlite3_open(maccyURL.path, &db), SQLITE_OK)
        sqlite3_exec(db, "CREATE TABLE ZHISTORYITEM (ZTITLE TEXT, ZAPPLICATION TEXT, ZPIN TEXT);", nil, nil, nil)
        sqlite3_exec(db, "INSERT INTO ZHISTORYITEM VALUES ('From Maccy', 'com.apple.Safari', 'p');", nil, nil, nil)
        sqlite3_close(db)

        let maccyBefore = try Data(contentsOf: maccyURL)
        let maccyCount = try ExportImportService.importMaccy(from: maccyURL, into: store)
        try expectEqual(maccyCount, 1)
        try expectEqual(try Data(contentsOf: maccyURL), maccyBefore, "Maccy file must never be modified")

        // 2. Simulated Flycut plist
        let flycutURL = dir.appendingPathComponent("com.generalarcade.flycut.plist")
        let plistDict: [String: Any] = [
            "store": [
                "jcList": [
                    ["Contents": "From Flycut 1", "Type": "NSStringPboardType"],
                    ["Contents": "From Flycut 2", "Type": "NSStringPboardType"],
                ]
            ]
        ]
        let plistData = try PropertyListSerialization.data(fromPropertyList: plistDict, format: .xml, options: 0)
        try plistData.write(to: flycutURL)

        let flycutCount = try ExportImportService.importFlycut(from: flycutURL, into: store)
        try expectEqual(flycutCount, 2)
        try expectEqual(try Data(contentsOf: flycutURL), plistData, "Flycut file must never be modified")
        try expectEqual(try store.itemCount(), 3)
    }
}
