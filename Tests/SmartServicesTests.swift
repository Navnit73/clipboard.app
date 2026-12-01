import AppKit
import CoreGraphics
import Foundation
import ClipDockCore

enum SmartServicesTests: TestSuite {
    static let suiteName = "v1.1 OCR, Paste-as-File, Usage Stats & Link Metadata"

    static var tests: [TestCase] {
        [
            TestCase(name: "paste-as-file exports text as .txt, JSON as .json, and image as .png", body: pasteAsFileCreatesTypedTempFiles),
            TestCase(name: "local usage stats compute reuses, top apps, and time-saved estimate", body: usageStatsComputation),
            TestCase(name: "Vision OCR extracts text from a rendered PNG image", body: visionOCRExtractsRenderedText),
            TestCase(name: "link metadata parser extracts title/favicon and blocks private/SSRF URLs", body: linkMetadataParsingAndSSRFGuard),
            TestCase(name: "capture processor stores IDE source anchor only when toggle is enabled", body: captureProcessorIDEAnchorToggle),
        ]
    }

    private static func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ClipDockV11Tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func pasteAsFileCreatesTypedTempFiles() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        let exportDir = dir.appendingPathComponent("ExportTmp", isDirectory: true)

        let textItem = ClipItem(type: .text, contentText: "Hello file", preview: "Hello file", contentHash: "f1")
        let txtURL = try PasteAsFileService.createFile(for: textItem, store: store, directory: exportDir)
        try expectEqual(txtURL.pathExtension, "txt")
        try expectEqual(try String(contentsOf: txtURL, encoding: .utf8), "Hello file")

        let jsonItem = ClipItem(type: .code, contentText: #"{"ok":true}"#, preview: "json", contentHash: "f2")
        let jsonURL = try PasteAsFileService.createFile(for: jsonItem, store: store, directory: exportDir)
        try expectEqual(jsonURL.pathExtension, "json")

        let imgBytes = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        let savedRel = try store.saveAttachment(imgBytes, fileExtension: "png")
        let imgItem = ClipItem(type: .image, filePath: savedRel, preview: "Image", contentHash: "f3")
        let pngURL = try PasteAsFileService.createFile(for: imgItem, store: store, directory: exportDir)
        try expectEqual(pngURL.pathExtension, "png")
        try expectEqual(try Data(contentsOf: pngURL), imgBytes)
    }

    static func usageStatsComputation() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        _ = try store.saveItem(ClipItem(
            type: .text, contentText: "a", preview: "a",
            sourceAppBundleID: "com.apple.Safari", sourceAppName: "Safari",
            useCount: 5, contentHash: "u1"
        ))
        _ = try store.saveItem(ClipItem(
            type: .code, contentText: "let x = 1", preview: "let x = 1",
            sourceAppBundleID: "com.apple.dt.Xcode", sourceAppName: "Xcode",
            useCount: 10, contentHash: "u2"
        ))

        let stats = try UsageStatsService.compute(from: store)
        try expectEqual(stats.totalItems, 2)
        try expectEqual(stats.totalReuses, 13) // (5 - 1) + (10 - 1) reused pastes
        try expect(stats.estimatedSecondsSaved > 0)
        try expect(!stats.formattedTimeSaved.isEmpty)
        try expectEqual(stats.topApps.count, 2)
    }

    static func visionOCRExtractsRenderedText() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let imgURL = dir.appendingPathComponent("ocr-sample.png")
        let width = 420
        let height = 120
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.white.setFill()
        NSBezierPath(rect: NSRect(x: 0, y: 0, width: width, height: height)).fill()
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.boldSystemFont(ofSize: 42),
            .foregroundColor: NSColor.black,
        ]
        ("CLIPDOCK 2026" as NSString).draw(at: NSPoint(x: 24, y: 36), withAttributes: attrs)
        NSGraphicsContext.restoreGraphicsState()
        try rep.representation(using: .png, properties: [:])!.write(to: imgURL)

        let recognized = try OCRService.recognizeTextSync(at: imgURL)
        try expect(recognized?.uppercased().contains("CLIPDOCK") == true, "Expected Vision OCR to read 'CLIPDOCK', got \(String(describing: recognized))")
    }

    static func linkMetadataParsingAndSSRFGuard() throws {
        let html = """
        <html><head>
        <title>  ClipDock &mdash; Privacy-First Clipboard  </title>
        <link rel="shortcut icon" href="/assets/favicon.png">
        </head><body></body></html>
        """
        let base = URL(string: "https://clipdock.app/docs")!
        let parsed = LinkMetadataService.parseHTML(html, baseURL: base)
        try expectEqual(parsed.title, "ClipDock — Privacy-First Clipboard")
        try expectEqual(parsed.faviconURL?.absoluteString, "https://clipdock.app/assets/favicon.png")

        // SSRF protection must block localhost, loopback, link-local, RFC1918, and non-HTTP schemes
        try expect(LinkMetadataService.isSafeRemoteURL(URL(string: "https://clipdock.app")!))
        try expect(!LinkMetadataService.isSafeRemoteURL(URL(string: "http://localhost:8080")!))
        try expect(!LinkMetadataService.isSafeRemoteURL(URL(string: "http://127.0.0.1/admin")!))
        try expect(!LinkMetadataService.isSafeRemoteURL(URL(string: "http://169.254.169.254/latest")!))
        try expect(!LinkMetadataService.isSafeRemoteURL(URL(string: "http://192.168.1.1")!))
        try expect(!LinkMetadataService.isSafeRemoteURL(URL(string: "file:///etc/passwd")!))
    }

    static func captureProcessorIDEAnchorToggle() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try ClipStore(directory: dir)
        let processor = ClipboardCaptureProcessor(store: store)
        var settings = AppSettings()
        settings.enableIDEAnchor = true

        let res1 = try processor.process(
            PasteboardSnapshot(
                text: "let x = 42",
                types: ["public.utf8-plain-text"],
                sourceAppBundleID: "com.microsoft.VSCode",
                sourceAppName: "Code",
                windowTitle: "ClipStore.swift — clipboard"
            ),
            settings: settings
        )
        guard case .captured(let item1) = res1 else {
            throw TestFailure(message: "Expected captured item", file: #filePath, line: #line)
        }
        try expectEqual(item1.sourceContext, "ClipStore.swift")

        settings.enableIDEAnchor = false
        let res2 = try processor.process(
            PasteboardSnapshot(
                text: "let y = 99",
                types: ["public.utf8-plain-text"],
                sourceAppBundleID: "com.microsoft.VSCode",
                sourceAppName: "Code",
                windowTitle: "Other.swift — clipboard"
            ),
            settings: settings
        )
        guard case .captured(let item2) = res2 else {
            throw TestFailure(message: "Expected captured item", file: #filePath, line: #line)
        }
        try expectEqual(item2.sourceContext, nil)
    }
}
