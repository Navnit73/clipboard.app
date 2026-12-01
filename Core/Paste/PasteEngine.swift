import AppKit
import ApplicationServices
import Carbon
import Foundation

public enum PasteMode: Equatable, Sendable {
    case standard
    case plainText
    case pasteAndEnter
}

public enum PasteResult: Equatable, Sendable {
    case copiedOnly
    case pasted
    case copiedAccessibilityMissing
}

public enum AccessibilityPermission {
    public static func isGranted() -> Bool {
        AXIsProcessTrusted()
    }

    public static func requestPrompt() -> Bool {
        let key = "AXTrustedCheckOptionPrompt" as CFString
        let options = [key: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    @MainActor
    public static func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

public enum PlainTextConverter {
    /// Extracts clean plain text, stripping RTF or HTML markup if needed.
    public static func convert(contentText: String?, richData: Data?) -> String? {
        if let text = contentText, !text.isEmpty {
            return text
        }
        guard let data = richData, !data.isEmpty else { return contentText }

        if let rtfAttr = try? NSAttributedString(
            data: data,
            options: [.documentType: NSAttributedString.DocumentType.rtf],
            documentAttributes: nil
        ) {
            return rtfAttr.string
        }

        if let htmlString = String(data: data, encoding: .utf8) {
            // Fast, main-thread-safe HTML tag stripper (avoids WebKit/NSAttributedString HTML thread restrictions).
            let withoutTags = htmlString.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
            return withoutTags
                .replacingOccurrences(of: "&amp;", with: "&")
                .replacingOccurrences(of: "&lt;", with: "<")
                .replacingOccurrences(of: "&gt;", with: ">")
                .replacingOccurrences(of: "&quot;", with: "\"")
                .replacingOccurrences(of: "&#39;", with: "'")
                .replacingOccurrences(of: "&nbsp;", with: " ")
        }

        return String(data: data, encoding: .utf8)
    }
}

public protocol PasteDriver: Sendable {
    func write(plainText: String?, richData: Data?, imageURL: URL?, filePaths: [String]) -> Int
    func isAccessibilityGranted() -> Bool
    func simulateCommandV(pressReturn: Bool)
}

public final class SystemPasteDriver: PasteDriver, @unchecked Sendable {
    public init() {}

    public func write(plainText: String?, richData: Data?, imageURL: URL?, filePaths: [String]) -> Int {
        let pb = NSPasteboard.general
        pb.clearContents()

        // Mark internal write so ClipboardMonitor skips re-capturing our own paste.
        pb.setString("1", forType: NSPasteboard.PasteboardType(PrivacyFilter.internalPasteboardType))

        if !filePaths.isEmpty {
            let urls = filePaths.map { URL(fileURLWithPath: $0) as NSURL }
            pb.writeObjects(urls)
        } else if let imageURL, let data = try? Data(contentsOf: imageURL) {
            pb.setData(data, forType: .png)
            if let img = NSImage(data: data), let tiff = img.tiffRepresentation {
                pb.setData(tiff, forType: .tiff)
            }
        } else {
            if let richData {
                pb.setData(richData, forType: .rtf)
            }
            if let plainText {
                pb.setString(plainText, forType: .string)
            }
        }

        return pb.changeCount
    }

    public func isAccessibilityGranted() -> Bool {
        AccessibilityPermission.isGranted()
    }

    public func simulateCommandV(pressReturn: Bool) {
        let source = CGEventSource(stateID: .hidSystemState)
        let vKey = CGKeyCode(kVK_ANSI_V)
        if let down = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: true),
           let up = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: false) {
            down.flags = .maskCommand
            up.flags = .maskCommand
            down.post(tap: .cghidEventTap)
            up.post(tap: .cghidEventTap)
        }

        if pressReturn {
            let returnKey = CGKeyCode(kVK_Return)
            if let rDown = CGEvent(keyboardEventSource: source, virtualKey: returnKey, keyDown: true),
               let rUp = CGEvent(keyboardEventSource: source, virtualKey: returnKey, keyDown: false) {
                // Shift+Enter triggers Paste+Enter; clear flags so the app sees a plain Return, not Shift+Return (newline in chat apps).
                rDown.flags = []
                rUp.flags = []
                rDown.post(tap: .cghidEventTap)
                rUp.post(tap: .cghidEventTap)
            }
        }
    }
}

public final class PasteEngine: @unchecked Sendable {
    let store: ClipStore
    private let driver: any PasteDriver
    private let onInternalWrite: (@Sendable (Int) -> Void)?

    public init(
        store: ClipStore,
        driver: any PasteDriver = SystemPasteDriver(),
        onInternalWrite: (@Sendable (Int) -> Void)? = nil
    ) {
        self.store = store
        self.driver = driver
        self.onInternalWrite = onInternalWrite
    }

    @discardableResult
    public func paste(
        _ item: ClipItem,
        mode: PasteMode = .standard,
        settings: AppSettings
    ) -> PasteResult {
        let forcePlain = (mode == .plainText) || (mode == .standard && settings.plainTextDefault)

        let plainText: String?
        let richData: Data?
        let imageURL: URL?
        let filePaths: [String]

        switch item.type {
        case .image:
            plainText = nil
            richData = nil
            imageURL = item.filePath.flatMap { store.attachmentURL(for: $0) }
            filePaths = []
        case .file:
            let paths = (item.contentText ?? "")
                .components(separatedBy: .newlines)
                .filter { !$0.isEmpty }
            plainText = forcePlain ? item.contentText : nil
            richData = nil
            imageURL = nil
            filePaths = forcePlain ? [] : paths
        default:
            plainText = PlainTextConverter.convert(contentText: item.contentText, richData: item.contentData)
            richData = forcePlain ? nil : item.contentData
            imageURL = nil
            filePaths = []
        }

        let changeCount = driver.write(
            plainText: plainText,
            richData: richData,
            imageURL: imageURL,
            filePaths: filePaths
        )
        onInternalWrite?(changeCount)

        // Update usage metadata cleanly in background
        var updated = item
        updated.lastUsedAt = Date()
        updated.useCount += 1
        try? store.updateItem(updated)

        return finishPaste(mode: mode, settings: settings)
    }

    @discardableResult
    public func pasteText(
        _ text: String,
        mode: PasteMode = .plainText,
        settings: AppSettings
    ) -> PasteResult {
        let changeCount = driver.write(plainText: text, richData: nil, imageURL: nil, filePaths: [])
        onInternalWrite?(changeCount)
        return finishPaste(mode: mode, settings: settings)
    }

    func writeFileURLs(_ paths: [String]) -> Int {
        driver.write(plainText: nil, richData: nil, imageURL: nil, filePaths: paths)
    }

    func notifyInternalWrite(_ changeCount: Int) {
        onInternalWrite?(changeCount)
    }

    func completePaste(mode: PasteMode, settings: AppSettings) -> PasteResult {
        finishPaste(mode: mode, settings: settings)
    }

    private func finishPaste(mode: PasteMode, settings: AppSettings) -> PasteResult {
        guard settings.autoPaste else {
            return .copiedOnly
        }
        guard driver.isAccessibilityGranted() else {
            return .copiedAccessibilityMissing
        }
        driver.simulateCommandV(pressReturn: mode == .pasteAndEnter)
        return .pasted
    }
}
