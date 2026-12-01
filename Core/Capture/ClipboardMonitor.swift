import AppKit
import CoreGraphics
import Foundation

@MainActor
public final class ClipboardMonitor {
    public let processor: ClipboardCaptureProcessor
    private let settingsProvider: () -> AppSettings
    public var onCapture: ((ClipItem) -> Void)?

    private var timer: Timer?
    private var lastChangeCount: Int
    private var ignoredInternalChangeCount: Int?

    public private(set) var isRunning: Bool = false

    public init(
        store: ClipStore,
        settingsProvider: @escaping () -> AppSettings,
        onCapture: ((ClipItem) -> Void)? = nil
    ) {
        self.processor = ClipboardCaptureProcessor(store: store)
        self.settingsProvider = settingsProvider
        self.onCapture = onCapture
        self.lastChangeCount = NSPasteboard.general.changeCount
    }

    public func start() {
        stop()
        lastChangeCount = NSPasteboard.general.changeCount
        let interval = Double(settingsProvider().normalized().pollingIntervalMs) / 1000.0
        let newTimer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.pollOnce()
            }
        }
        newTimer.tolerance = min(0.1, interval * 0.25)
        RunLoop.main.add(newTimer, forMode: .common)
        self.timer = newTimer
        self.isRunning = true
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
        isRunning = false
    }

    public func restartWithUpdatedInterval() {
        if isRunning { start() }
    }

    /// Suppresses re-capture when ClipDock itself writes to the pasteboard.
    public func markInternalWrite(changeCount: Int) {
        ignoredInternalChangeCount = changeCount
        lastChangeCount = changeCount
    }

    public func pollOnce() {
        let pb = NSPasteboard.general
        let currentCount = pb.changeCount
        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount

        if ignoredInternalChangeCount == currentCount {
            ignoredInternalChangeCount = nil
            return
        }

        // Re-check pasteboard types safely before reading to avoid transient disappearance races.
        guard let types = pb.types, !types.isEmpty else { return }
        let typeNames = types.map(\.rawValue)

        let settings = settingsProvider()
        let frontApp = NSWorkspace.shared.frontmostApplication
        let bundleID = frontApp?.bundleIdentifier
        let appName = frontApp?.localizedName
        let needsWindowTitle = settings.windowAwarePause
            || (settings.enableIDEAnchor && IDESourceAnchor.isIDE(bundleID: bundleID))
        let windowTitle: String? = needsWindowTitle
            ? Self.frontmostWindowTitle(forPID: frontApp?.processIdentifier)
            : nil

        // Fast privacy pre-check before copying large pasteboard blobs into memory
        if PrivacyFilter.ignoreReason(
            sourceAppBundleID: bundleID,
            windowTitle: windowTitle,
            pasteboardTypes: typeNames,
            settings: settings
        ) != nil {
            return
        }

        // Re-check pasteboard hasn't changed mid-read
        guard pb.changeCount == currentCount else { return }

        let fileURLs = (pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
        let filePaths = fileURLs.map(\.path)

        var imageData: Data?
        var imageExt = "png"
        if filePaths.isEmpty {
            if let png = pb.data(forType: .png), !png.isEmpty {
                imageData = png
                imageExt = "png"
            } else if let tiff = pb.data(forType: .tiff), !tiff.isEmpty,
                      let rep = NSBitmapImageRep(data: tiff),
                      let png = rep.representation(using: .png, properties: [:]) {
                imageData = png
                imageExt = "png"
            }
        }

        let text = pb.string(forType: .string)
        let richData = pb.data(forType: .rtf) ?? pb.data(forType: .html)

        let snapshot = PasteboardSnapshot(
            text: text,
            richData: richData,
            imageData: imageData,
            imageExtension: imageExt,
            filePaths: filePaths,
            types: typeNames,
            sourceAppBundleID: bundleID,
            sourceAppName: appName,
            windowTitle: windowTitle
        )

        if let result = try? processor.process(snapshot, settings: settings),
           case .captured(let item) = result {
            onCapture?(item)
        }
    }

    private static func frontmostWindowTitle(forPID pid: pid_t?) -> String? {
        guard let pid,
              let infoList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return nil }

        for info in infoList {
            if let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t,
               ownerPID == pid,
               let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
               let name = info[kCGWindowName as String] as? String, !name.isEmpty {
                return name
            }
        }
        return nil
    }
}
