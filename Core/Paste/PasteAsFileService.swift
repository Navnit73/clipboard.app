import Foundation

public enum PasteAsFileError: Error, LocalizedError, Sendable {
    case emptyContent
    case missingAttachment

    public var errorDescription: String? {
        switch self {
        case .emptyContent: "This clip has no content to save as a file."
        case .missingAttachment: "The image attachment file could not be found."
        }
    }
}

public enum PasteAsFileService {
    public static func defaultExportDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("ClipDock-PasteAsFile", isDirectory: true)
    }

    /// Writes a ClipItem to a typed temporary file (.txt, .json, or .png) suitable for pasting as a file URL.
    public static func createFile(
        for item: ClipItem,
        store: ClipStore,
        directory: URL = defaultExportDirectory()
    ) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let shortID = String(item.id.uuidString.prefix(8)).lowercased()

        if item.type == .image {
            guard let rel = item.filePath,
                  let sourceURL = store.attachmentURL(for: rel),
                  FileManager.default.fileExists(atPath: sourceURL.path)
            else {
                throw PasteAsFileError.missingAttachment
            }
            let dest = directory.appendingPathComponent("clipdock-\(shortID).png")
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.copyItem(at: sourceURL, to: dest)
            return dest
        }

        guard let text = PlainTextConverter.convert(contentText: item.contentText, richData: item.contentData),
              !text.isEmpty
        else {
            throw PasteAsFileError.emptyContent
        }

        let ext = preferredTextExtension(for: text)
        let dest = directory.appendingPathComponent("clipdock-\(shortID).\(ext)")
        try Data(text.utf8).write(to: dest, options: .atomic)
        return dest
    }

    private static func preferredTextExtension(for text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if (trimmed.hasPrefix("{") && trimmed.hasSuffix("}")) || (trimmed.hasPrefix("[") && trimmed.hasSuffix("]")),
           let data = trimmed.data(using: .utf8),
           (try? JSONSerialization.jsonObject(with: data)) != nil {
            return "json"
        }
        return "txt"
    }
}

extension PasteEngine {
    /// Writes the clip as a temporary file (.txt/.json/.png) and places its file URL on NSPasteboard.
    @discardableResult
    public func pasteAsFile(_ item: ClipItem, settings: AppSettings) throws -> (url: URL, result: PasteResult) {
        let fileURL = try PasteAsFileService.createFile(for: item, store: store)
        let changeCount = writeFileURLs([fileURL.path])
        notifyInternalWrite(changeCount)
        let result = completePaste(mode: .standard, settings: settings)
        return (fileURL, result)
    }
}
