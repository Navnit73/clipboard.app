import Foundation
import ClipDockCore

enum ClipStoreTests: TestSuite {
    static let suiteName = "ClipStore"

    static var tests: [TestCase] {
        [
            TestCase(name: "saves and fetches ClipItem preserving every field", body: saveAndFetchRoundTripsAllFields),
            TestCase(name: "deduplication moves duplicate to top and preserves pin and title", body: deduplicationMovesDuplicateToTopAndPreservesPinAndTitle),
            TestCase(name: "search supports FTS5 prefix, OCR/title/app, and punctuation", body: searchMatchesFTSPrefixAndPunctuationTokens),
            TestCase(name: "filters work by type, sourceApp, pinboard, pinnedOnly, and date", body: filterByTypeSourceAppPinboardPinnedAndDate),
            TestCase(name: "retention enforces expiry, age, and maxItems while exempting pinned", body: retentionEnforcesExpiryAgeAndCountWhileExemptingPinned),
            TestCase(name: "clear unpinned keeps pinned and clearAll cleans files", body: clearOperationsCleanDatabaseAndAttachments),
            TestCase(name: "pinboard and snippet CRUD works and deleting pinboard preserves items", body: pinboardAndSnippetCRUDAndSetNull),
            TestCase(name: "FTS5 search completes under 50 ms across 10,000 items", body: searchPerformanceAtTenThousandItems),
            TestCase(name: "blocks path traversal in attachment paths and extensions", body: blocksPathTraversalInAttachments),
            TestCase(name: "deduplication cleans up orphaned duplicate attachment file", body: deduplicationDeletesOrphanedAttachment),
            TestCase(name: "saveItem enforces 1 MB text cap at storage boundary", body: saveItemEnforcesOneMBTextCap),
            TestCase(name: "multi-word mid-word substring search matches non-adjacent tokens", body: searchMatchesMultiWordMidWordSubstrings),
            TestCase(name: "itemCount returns exact row count without hydrating items", body: itemCountMatchesStoredRows),
            TestCase(name: "insertBatch deduplicates duplicate hashes", body: insertBatchDeduplicatesHashes),
        ]
    }

    private static func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ClipDockTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func saveAndFetchRoundTripsAllFields() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        let pinboard = Pinboard(name: "Work", colorHex: "#3B6CF6", sortOrder: 1)
        try store.savePinboard(pinboard)

        let created = Date(timeIntervalSince1970: 1_700_000_000)
        let used = Date(timeIntervalSince1970: 1_700_000_120)
        let expires = Date(timeIntervalSince1970: 1_700_003_600)
        let richBlob = Data("{\\rtf1 hello}".utf8)

        let item = ClipItem(
            type: .richText,
            contentText: "hello rich",
            contentData: richBlob,
            filePath: "sample.png",
            ocrText: "detected text",
            customTitle: "Greeting",
            preview: "hello rich",
            sourceAppBundleID: "com.apple.Notes",
            sourceAppName: "Notes",
            sourceContext: "main.swift:42",
            createdAt: created,
            lastUsedAt: used,
            useCount: 3,
            isPinned: true,
            pinboardID: pinboard.id,
            isSensitive: true,
            expiresAt: expires,
            contentHash: ContentUtils.sha256("hello rich")
        )

        let saved = try store.saveItem(item)
        let fetched = try store.fetchItem(id: saved.id)
        try expectEqual(fetched, item)
    }

    static func deduplicationMovesDuplicateToTopAndPreservesPinAndTitle() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        let board = Pinboard(name: "Replies", colorHex: "#1F9D6B", sortOrder: 0)
        try store.savePinboard(board)

        let t1 = Date(timeIntervalSince1970: 1_700_000_000)
        let t2 = Date(timeIntervalSince1970: 1_700_000_060)
        let t3 = Date(timeIntervalSince1970: 1_700_000_120)

        let first = ClipItem(
            type: .text,
            contentText: "same text",
            customTitle: "Saved Reply",
            preview: "same text",
            sourceAppBundleID: "com.apple.mail",
            sourceAppName: "Mail",
            createdAt: t1,
            lastUsedAt: t1,
            useCount: 1,
            isPinned: true,
            pinboardID: board.id,
            contentHash: ContentUtils.sha256("same text")
        )
        let second = ClipItem(
            type: .text,
            contentText: "other text",
            preview: "other text",
            createdAt: t2,
            lastUsedAt: t2,
            contentHash: ContentUtils.sha256("other text")
        )

        let savedFirst = try store.saveItem(first)
        _ = try store.saveItem(second)

        let duplicateCopy = ClipItem(
            type: .text,
            contentText: "same text",
            preview: "same text",
            sourceAppBundleID: "com.apple.Safari",
            sourceAppName: "Safari",
            createdAt: t3,
            lastUsedAt: t3,
            contentHash: ContentUtils.sha256("same text")
        )
        let merged = try store.saveItem(duplicateCopy)

        let items = try store.fetchItems()
        try expectEqual(items.count, 2)
        try expectEqual(items[0].id, savedFirst.id)
        try expectEqual(merged.id, savedFirst.id)
        try expectEqual(items[0].useCount, 2)
        try expectEqual(items[0].lastUsedAt, t3)
        try expectEqual(items[0].isPinned, true)
        try expectEqual(items[0].pinboardID, board.id)
        try expectEqual(items[0].customTitle, "Saved Reply")
        try expectEqual(items[0].sourceAppName, "Safari")
    }

    static func searchMatchesFTSPrefixAndPunctuationTokens() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        let t = Date(timeIntervalSince1970: 1_700_000_000)

        _ = try store.saveItem(ClipItem(
            type: .code,
            contentText: "func renderClipDock() { print(\"#3B6CF6\") }",
            customTitle: "Theme Helper",
            preview: "func renderClipDock()",
            sourceAppBundleID: "com.apple.dt.Xcode",
            sourceAppName: "Xcode",
            createdAt: t,
            lastUsedAt: t,
            contentHash: ContentUtils.sha256("code1")
        ))
        _ = try store.saveItem(ClipItem(
            type: .image,
            contentText: nil,
            ocrText: "Invoice 2026 Total $420",
            preview: "Screenshot",
            sourceAppBundleID: "com.apple.Preview",
            sourceAppName: "Preview",
            createdAt: t.addingTimeInterval(10),
            lastUsedAt: t.addingTimeInterval(10),
            contentHash: ContentUtils.sha256("img1")
        ))
        _ = try store.saveItem(ClipItem(
            type: .link,
            contentText: "https://example.com/docs?tab=privacy&ref=1",
            preview: "https://example.com/docs?tab=privacy&ref=1",
            sourceAppBundleID: "com.apple.Safari",
            sourceAppName: "Safari",
            createdAt: t.addingTimeInterval(20),
            lastUsedAt: t.addingTimeInterval(20),
            contentHash: ContentUtils.sha256("link1")
        ))

        try expectEqual(try store.fetchItems(filter: ClipQuery(searchText: "render")).count, 1)
        try expectEqual(try store.fetchItems(filter: ClipQuery(searchText: "Dock")).count, 1)
        try expectEqual(try store.fetchItems(filter: ClipQuery(searchText: "Theme")).count, 1)
        try expectEqual(try store.fetchItems(filter: ClipQuery(searchText: "Invoice")).count, 1)
        try expectEqual(try store.fetchItems(filter: ClipQuery(searchText: "#3B6CF6")).count, 1)
        try expectEqual(try store.fetchItems(filter: ClipQuery(searchText: "tab=privacy")).count, 1)

        let hostile = try store.fetchItems(filter: ClipQuery(searchText: "OR NOT \"unterminated* ()"))
        try expect(hostile.isEmpty, "Hostile FTS5 input should safely return empty")
    }

    static func filterByTypeSourceAppPinboardPinnedAndDate() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        let board = Pinboard(name: "Links", colorHex: "#0E8FA3", sortOrder: 0)
        try store.savePinboard(board)

        let oldDate = Date(timeIntervalSince1970: 1_700_000_000)
        let newDate = Date(timeIntervalSince1970: 1_700_100_000)

        _ = try store.saveItem(ClipItem(
            type: .link,
            contentText: "https://apple.com",
            preview: "https://apple.com",
            sourceAppBundleID: "com.apple.Safari",
            sourceAppName: "Safari",
            createdAt: oldDate,
            lastUsedAt: oldDate,
            isPinned: true,
            pinboardID: board.id,
            contentHash: ContentUtils.sha256("https://apple.com")
        ))
        _ = try store.saveItem(ClipItem(
            type: .text,
            contentText: "plain note",
            preview: "plain note",
            sourceAppBundleID: "com.apple.Notes",
            sourceAppName: "Notes",
            createdAt: newDate,
            lastUsedAt: newDate,
            isPinned: false,
            contentHash: ContentUtils.sha256("plain note")
        ))

        try expectEqual(try store.fetchItems(filter: ClipQuery(type: .link)).count, 1)
        try expectEqual(try store.fetchItems(filter: ClipQuery(sourceAppBundleID: "com.apple.Notes")).count, 1)
        try expectEqual(try store.fetchItems(filter: ClipQuery(pinboardID: board.id)).count, 1)
        try expectEqual(try store.fetchItems(filter: ClipQuery(pinnedOnly: true)).count, 1)
        try expectEqual(try store.fetchItems(filter: ClipQuery(since: Date(timeIntervalSince1970: 1_700_050_000))).count, 1)
    }

    static func retentionEnforcesExpiryAgeAndCountWhileExemptingPinned() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        let now = Date(timeIntervalSince1970: 1_700_864_000)
        let tenDaysAgo = now.addingTimeInterval(-10 * 86_400)

        let expiredPath = try store.saveAttachment(Data("secret-img".utf8), fileExtension: "png")
        let expired = try store.saveItem(ClipItem(
            type: .image,
            filePath: expiredPath,
            preview: "Sensitive image",
            createdAt: now.addingTimeInterval(-600),
            lastUsedAt: now.addingTimeInterval(-600),
            isPinned: true,
            isSensitive: true,
            expiresAt: now.addingTimeInterval(-1),
            contentHash: ContentUtils.sha256("expired")
        ))

        let oldPinned = try store.saveItem(ClipItem(
            type: .text,
            contentText: "keep pinned",
            preview: "keep pinned",
            createdAt: tenDaysAgo,
            lastUsedAt: tenDaysAgo,
            isPinned: true,
            contentHash: ContentUtils.sha256("keep pinned")
        ))

        _ = try store.saveItem(ClipItem(
            type: .text,
            contentText: "old unpinned",
            preview: "old unpinned",
            createdAt: tenDaysAgo,
            lastUsedAt: tenDaysAgo,
            isPinned: false,
            contentHash: ContentUtils.sha256("old unpinned")
        ))

        var freshIDs: [UUID] = []
        for idx in 1...4 {
            let ts = now.addingTimeInterval(Double(-100 + idx * 10))
            let saved = try store.saveItem(ClipItem(
                type: .text,
                contentText: "fresh-\(idx)",
                preview: "fresh-\(idx)",
                createdAt: ts,
                lastUsedAt: ts,
                isPinned: false,
                contentHash: ContentUtils.sha256("fresh-\(idx)")
            ))
            freshIDs.append(saved.id)
        }

        let deletedCount = try store.enforceRetention(maxItems: 2, retentionDays: 7, now: now)
        try expectEqual(deletedCount, 4)

        let remaining = try store.fetchItems()
        let remainingIDs = Set(remaining.map(\.id))
        try expectEqual(remainingIDs, Set([oldPinned.id, freshIDs[2], freshIDs[3]]))
        try expect(!remainingIDs.contains(expired.id), "Expired item must be purged")
        let expiredURL = store.attachmentURL(for: expiredPath)
        try expect(expiredURL == nil || !FileManager.default.fileExists(atPath: expiredURL!.path), "Expired attachment file must be removed")
    }

    static func clearOperationsCleanDatabaseAndAttachments() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        let pinnedFile = try store.saveAttachment(Data(repeating: 0xAA, count: 128), fileExtension: "png")
        let unpinnedFile = try store.saveAttachment(Data(repeating: 0xBB, count: 256), fileExtension: "png")

        let pinned = try store.saveItem(ClipItem(
            type: .image,
            filePath: pinnedFile,
            preview: "Pinned img",
            isPinned: true,
            contentHash: ContentUtils.sha256("pinned-img")
        ))
        _ = try store.saveItem(ClipItem(
            type: .image,
            filePath: unpinnedFile,
            preview: "Unpinned img",
            isPinned: false,
            contentHash: ContentUtils.sha256("unpinned-img")
        ))

        let sizeBefore = try store.storageUsageBytes()
        try expect(sizeBefore >= 384, "Storage usage should include attachment bytes")

        try store.clearUnpinned()
        let afterUnpinned = try store.fetchItems()
        try expectEqual(afterUnpinned.map(\.id), [pinned.id])
        try expect(!FileManager.default.fileExists(atPath: store.attachmentURL(for: unpinnedFile)!.path))
        try expect(FileManager.default.fileExists(atPath: store.attachmentURL(for: pinnedFile)!.path))

        try store.clearAll()
        try expect(try store.fetchItems().isEmpty, "clearAll must remove all items")
        try expect(!FileManager.default.fileExists(atPath: store.attachmentURL(for: pinnedFile)!.path))
    }

    static func pinboardAndSnippetCRUDAndSetNull() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        let board = Pinboard(name: "Addresses", colorHex: "#E8A317", sortOrder: 2)
        try store.savePinboard(board)

        let item = try store.saveItem(ClipItem(
            type: .text,
            contentText: "1 Infinite Loop",
            preview: "1 Infinite Loop",
            isPinned: true,
            pinboardID: board.id,
            contentHash: ContentUtils.sha256("1 Infinite Loop")
        ))
        let snippet = Snippet(title: "Home", body: "1 Infinite Loop", abbreviation: ";addr", pinboardID: board.id)
        try store.saveSnippet(snippet)

        try expectEqual(try store.fetchPinboards(), [board])
        try expectEqual(try store.fetchSnippets(), [snippet])

        try store.deletePinboard(id: board.id)
        try expect(try store.fetchPinboards().isEmpty)

        let reloadedItem = try store.fetchItem(id: item.id)
        try expectEqual(reloadedItem?.pinboardID, nil)
        try expectEqual(reloadedItem?.contentText, "1 Infinite Loop")

        let reloadedSnippets = try store.fetchSnippets()
        try expectEqual(reloadedSnippets.count, 1)
        try expectEqual(reloadedSnippets[0].pinboardID, nil)

        try store.deleteSnippet(id: snippet.id)
        try expect(try store.fetchSnippets().isEmpty)
    }

    static func searchPerformanceAtTenThousandItems() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        var batch: [ClipItem] = []
        batch.reserveCapacity(10_000)
        for i in 0..<10_000 {
            let text = i == 7_777
                ? "Needle quantumclipboard telemetry report 2026"
                : "Regular clipboard entry number \(i) from daily editing session"
            batch.append(ClipItem(
                type: .text,
                contentText: text,
                preview: text,
                createdAt: base.addingTimeInterval(Double(i)),
                lastUsedAt: base.addingTimeInterval(Double(i)),
                contentHash: "hash-\(i)"
            ))
        }
        try store.insertBatch(batch)

        let start = ContinuousClock.now
        let results = try store.fetchItems(filter: ClipQuery(searchText: "quantumclipboard"))
        let elapsed = ContinuousClock.now - start

        try expectEqual(results.count, 1)
        try expect(results[0].contentText?.contains("quantumclipboard") == true)
        try expect(elapsed < .milliseconds(50), "Search took \(elapsed), expected < 50 ms")
    }

    static func blocksPathTraversalInAttachments() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)

        // Malicious extension with path separators must be sanitized to safe filename inside Attachments/
        let savedPath = try store.saveAttachment(Data("ok".utf8), fileExtension: "png/../../evil")
        try expect(!savedPath.contains("/"), "Saved filename must not contain path separators")
        try expect(!savedPath.contains(".."), "Saved filename must not contain parent traversal")

        // Outside canary file must NEVER be resolved or deleted by a traversal filePath
        let canary = dir.appendingPathComponent("canary.txt")
        try Data("do-not-delete".utf8).write(to: canary)

        try expect(store.attachmentURL(for: "../canary.txt") == nil, "Traversal path must resolve to nil")
        try expect(store.attachmentURL(for: canary.path) == nil, "Absolute path must resolve to nil")

        let malicious = try store.saveItem(ClipItem(
            type: .image,
            filePath: "../canary.txt",
            preview: "bad",
            contentHash: ContentUtils.sha256("bad-traversal")
        ))
        try store.deleteItem(id: malicious.id)
        try expect(FileManager.default.fileExists(atPath: canary.path), "Deleting item must never delete files outside Attachments/")
    }

    static func deduplicationDeletesOrphanedAttachment() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        let imgBytes = Data(repeating: 0x42, count: 64)
        let hash = ContentUtils.sha256(imgBytes)

        let firstFile = try store.saveAttachment(imgBytes, fileExtension: "png")
        _ = try store.saveItem(ClipItem(
            type: .image,
            filePath: firstFile,
            preview: "Image",
            contentHash: hash
        ))

        let duplicateFile = try store.saveAttachment(imgBytes, fileExtension: "png")
        _ = try store.saveItem(ClipItem(
            type: .image,
            filePath: duplicateFile,
            preview: "Image",
            contentHash: hash
        ))

        try expect(FileManager.default.fileExists(atPath: store.attachmentURL(for: firstFile)!.path), "Original attachment must stay")
        try expect(!FileManager.default.fileExists(atPath: store.attachmentURL(for: duplicateFile)!.path), "Orphan duplicate attachment must be deleted")
    }

    static func saveItemEnforcesOneMBTextCap() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        let oversized = String(repeating: "z", count: ContentUtils.maxTextBytes + 4096)
        let saved = try store.saveItem(ClipItem(
            type: .text,
            contentText: oversized,
            preview: "oversized",
            contentHash: ContentUtils.sha256("oversized")
        ))
        let loaded = try store.fetchItem(id: saved.id)
        try expectEqual(loaded?.contentText?.utf8.count, ContentUtils.maxTextBytes)
    }

    static func searchMatchesMultiWordMidWordSubstrings() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        _ = try store.saveItem(ClipItem(
            type: .code,
            contentText: "func renderClipDock() { return themeHelper }",
            preview: "func renderClipDock()",
            contentHash: ContentUtils.sha256("multi-mid")
        ))

        let matches = try store.fetchItems(filter: ClipQuery(searchText: "Dock Helper"))
        try expectEqual(matches.count, 1)
    }

    static func itemCountMatchesStoredRows() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        try expectEqual(try store.itemCount(), 0)

        let a = try store.saveItem(ClipItem(type: .text, contentText: "a", preview: "a", contentHash: "ha"))
        _ = try store.saveItem(ClipItem(type: .text, contentText: "b", preview: "b", contentHash: "hb"))
        try expectEqual(try store.itemCount(), 2)

        try store.deleteItem(id: a.id)
        try expectEqual(try store.itemCount(), 1)
    }

    static func insertBatchDeduplicatesHashes() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        let t1 = Date(timeIntervalSince1970: 1_700_000_000)
        let t2 = Date(timeIntervalSince1970: 1_700_000_060)

        try store.insertBatch([
            ClipItem(type: .text, contentText: "dup", preview: "dup", createdAt: t1, lastUsedAt: t1, contentHash: "same-hash"),
            ClipItem(type: .text, contentText: "dup", preview: "dup", createdAt: t2, lastUsedAt: t2, contentHash: "same-hash"),
            ClipItem(type: .text, contentText: "unique", preview: "unique", createdAt: t2, lastUsedAt: t2, contentHash: "uniq-hash"),
        ])

        try expectEqual(try store.itemCount(), 2)
    }
}
