import Foundation

public struct PasteboardSnapshot: Sendable {
    public var text: String?
    public var richData: Data?
    public var imageData: Data?
    public var imageExtension: String
    public var filePaths: [String]
    public var types: [String]
    public var sourceAppBundleID: String?
    public var sourceAppName: String?
    public var windowTitle: String?

    public init(
        text: String? = nil,
        richData: Data? = nil,
        imageData: Data? = nil,
        imageExtension: String = "png",
        filePaths: [String] = [],
        types: [String] = [],
        sourceAppBundleID: String? = nil,
        sourceAppName: String? = nil,
        windowTitle: String? = nil
    ) {
        self.text = text
        self.richData = richData
        self.imageData = imageData
        self.imageExtension = imageExtension
        self.filePaths = filePaths
        self.types = types
        self.sourceAppBundleID = sourceAppBundleID
        self.sourceAppName = sourceAppName
        self.windowTitle = windowTitle
    }
}

public enum CaptureResult: Equatable, Sendable {
    case captured(ClipItem)
    case ignored(CaptureIgnoreReason)
}

public final class ClipboardCaptureProcessor: @unchecked Sendable {
    private let store: ClipStore
    private let lock = NSLock()
    private var _isPaused = false
    private var _ignoreNextCopy = false

    public var isPaused: Bool {
        get { lock.withLock { _isPaused } }
        set { lock.withLock { _isPaused = newValue } }
    }

    public var ignoreNextCopy: Bool {
        get { lock.withLock { _ignoreNextCopy } }
        set { lock.withLock { _ignoreNextCopy = newValue } }
    }

    public init(store: ClipStore) {
        self.store = store
    }

    public func process(
        _ snapshot: PasteboardSnapshot,
        settings: AppSettings,
        now: Date = Date()
    ) throws -> CaptureResult {
        if isPaused {
            return .ignored(.paused)
        }

        let shouldConsumeSkip: Bool = lock.withLock {
            if _ignoreNextCopy {
                _ignoreNextCopy = false
                return true
            }
            return false
        }
        if shouldConsumeSkip {
            return .ignored(.ignoreNextCopy)
        }

        if let reason = PrivacyFilter.ignoreReason(
            sourceAppBundleID: snapshot.sourceAppBundleID,
            windowTitle: snapshot.windowTitle,
            pasteboardTypes: snapshot.types,
            settings: settings
        ) {
            return .ignored(reason)
        }

        let hasImage = snapshot.imageData != nil && !(snapshot.imageData?.isEmpty ?? true)
        let hasFiles = !snapshot.filePaths.isEmpty
        let rawText = snapshot.text
        let hasText = !(rawText?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        let hasRich = snapshot.richData != nil && !(snapshot.richData?.isEmpty ?? true)

        guard hasImage || hasFiles || hasText || hasRich else {
            return .ignored(.empty)
        }

        // Enforce max image size before touching disk
        if hasImage, let imgData = snapshot.imageData {
            let maxBytes = max(1, settings.maxImageSizeMB) * 1_048_576
            if imgData.count > maxBytes {
                return .ignored(.imageTooLarge)
            }
        }

        let detectedType = ContentTypeDetector.detect(
            text: hasFiles ? snapshot.filePaths.joined(separator: "\n") : rawText,
            hasRichData: hasRich,
            hasImage: hasImage,
            hasFiles: hasFiles
        )

        var storedText: String?
        var storedFilePath: String?
        var preview: String
        var contentHash: String
        var isSensitive = false
        var expiresAt: Date?

        switch detectedType {
        case .image:
            guard let imgData = snapshot.imageData else { return .ignored(.empty) }
            contentHash = ContentUtils.sha256(imgData)
            storedFilePath = try store.saveAttachment(imgData, fileExtension: snapshot.imageExtension)
            let kb = max(1, imgData.count / 1024)
            preview = "Image (\(kb) KB)"

        case .file:
            let joined = snapshot.filePaths.joined(separator: "\n")
            storedText = ContentUtils.truncateUTF8(joined)
            contentHash = ContentUtils.sha256("file:" + joined)
            let names = snapshot.filePaths.map { URL(fileURLWithPath: $0).lastPathComponent }
            preview = names.count == 1 ? names[0] : "\(names[0]) +\(names.count - 1) files"

        default:
            let textValue = rawText ?? ""
            let capped = ContentUtils.truncateUTF8(textValue)
            storedText = capped
            contentHash = ContentUtils.sha256(capped)

            if let kind = SensitiveDetector.detect(capped) {
                isSensitive = true
                let expirySeconds = TimeInterval(settings.normalized().sensitiveExpiryMinutes * 60)
                expiresAt = now.addingTimeInterval(expirySeconds)
                preview = SensitiveDetector.mask(capped, kind: kind)
            } else {
                preview = ContentUtils.makePreview(from: capped)
            }
        }

        let sourceContext = settings.enableIDEAnchor
            ? IDESourceAnchor.extract(bundleID: snapshot.sourceAppBundleID, windowTitle: snapshot.windowTitle)
            : nil

        let item = ClipItem(
            type: detectedType,
            contentText: storedText,
            contentData: detectedType == .richText ? snapshot.richData : nil,
            filePath: storedFilePath,
            preview: preview,
            sourceAppBundleID: snapshot.sourceAppBundleID,
            sourceAppName: snapshot.sourceAppName,
            sourceContext: sourceContext,
            createdAt: now,
            lastUsedAt: now,
            useCount: 1,
            isPinned: false,
            pinboardID: nil,
            isSensitive: isSensitive,
            expiresAt: expiresAt,
            contentHash: contentHash
        )

        let saved = try store.saveItem(item)
        return .captured(saved)
    }
}
