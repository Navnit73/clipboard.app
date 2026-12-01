import AppKit
import ClipDockCore
import Foundation
import SwiftUI

public enum FilterChip: String, CaseIterable, Identifiable, Sendable {
    case all
    case text
    case link
    case image
    case file
    case code
    case pinned

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .all: "All"
        case .text: "Text"
        case .link: "Links"
        case .image: "Images"
        case .file: "Files"
        case .code: "Code"
        case .pinned: "Pinned"
        }
    }

    public var symbolName: String {
        switch self {
        case .all: "square.grid.2x2"
        case .text: "doc.text"
        case .link: "link"
        case .image: "photo"
        case .file: "doc"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .pinned: "pin.fill"
        }
    }

    public var clipType: ClipItemType? {
        switch self {
        case .all, .pinned: nil
        case .text: .text
        case .link: .link
        case .image: .image
        case .file: .file
        case .code: .code
        }
    }
}

public enum DateFilterRange: String, CaseIterable, Identifiable, Sendable {
    case any
    case today
    case last7Days
    case last30Days

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .any: "Any time"
        case .today: "Today"
        case .last7Days: "Last 7 days"
        case .last30Days: "Last 30 days"
        }
    }

    public var startDate: Date? {
        let cal = Calendar.current
        switch self {
        case .any: return nil
        case .today: return cal.startOfDay(for: Date())
        case .last7Days: return Date().addingTimeInterval(-7 * 86_400)
        case .last30Days: return Date().addingTimeInterval(-30 * 86_400)
        }
    }
}

public enum PanelTab: String, CaseIterable, Identifiable, Sendable {
    case history
    case snippets
    case queue

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .history: "History"
        case .snippets: "Snippets"
        case .queue: "Queue"
        }
    }

    public var symbolName: String {
        switch self {
        case .history: "clock"
        case .snippets: "text.badge.star"
        case .queue: "list.number"
        }
    }
}

@MainActor
public final class ClipDockController: ObservableObject {
    public let store: ClipStore
    public let settingsStore: SettingsStore
    public let monitor: ClipboardMonitor
    public let pasteEngine: PasteEngine
    public let pasteQueue: PasteQueue
    public let hotkeyManager: GlobalHotkeyManager

    @Published public var settings: AppSettings
    @Published public var items: [ClipItem] = []
    @Published public var recentFive: [ClipItem] = []
    @Published public var pinboards: [Pinboard] = []
    @Published public var snippets: [Snippet] = []
    @Published public var sourceApps: [AppUsageStat] = []
    @Published public var storageStats: StorageStats?
    @Published public var usageStats: LocalUsageStats?
    @Published public var faviconCache: [UUID: NSImage] = [:]

    @Published public var searchText: String = "" { didSet { refreshItems() } }
    @Published public var selectedChip: FilterChip = .all { didSet { refreshItems() } }
    @Published public var selectedPinboardID: UUID? = nil { didSet { refreshItems() } }
    @Published public var selectedSourceApp: String? = nil { didSet { refreshItems() } }
    @Published public var selectedDateRange: DateFilterRange = .any { didSet { refreshItems() } }
    @Published public var activeTab: PanelTab = .history

    @Published public var selectedIndex: Int = 0
    @Published public var panelOpenCount: Int = 0
    @Published public var previewItem: ClipItem?
    @Published public var showActionMenu: Bool = false
    @Published public var statusMessage: String?

    @Published public var isPaused: Bool = false
    @Published public var ignoreNextCopy: Bool = false
    @Published public var queueActive: Bool = false
    @Published public var queueEntries: [QueueEntry] = []
    @Published public var signatureChangedOnLaunch: Bool = false

    public var onClosePanel: ((_ immediate: Bool) -> Void)?
    public var onOpenPanel: (() -> Void)?
    public var onTogglePanel: (() -> Void)?
    public var onOpenSettings: (() -> Void)?
    public var onOpenFixIt: (() -> Void)?
    public var onOpenOnboarding: (() -> Void)?
    public var onSettingsChanged: ((AppSettings) -> Void)?
    public var onMenuBarNeedsRefresh: (() -> Void)?

    public init(store: ClipStore, settingsStore: SettingsStore = SettingsStore()) {
        self.store = store
        self.settingsStore = settingsStore
        self.settings = settingsStore.load()
        self.pasteQueue = PasteQueue()
        self.hotkeyManager = GlobalHotkeyManager()

        let settingsStoreRef = settingsStore
        let liveMonitor = ClipboardMonitor(
            store: store,
            settingsProvider: { settingsStoreRef.load() }
        )
        self.monitor = liveMonitor
        self.pasteEngine = PasteEngine(store: store, onInternalWrite: { [weak liveMonitor] changeCount in
            Task { @MainActor in
                liveMonitor?.markInternalWrite(changeCount: changeCount)
            }
        })
        self.signatureChangedOnLaunch = DiagnosticsService.detectSignatureChange()

        liveMonitor.onCapture = { [weak self] item in
            self?.handleCapturedItem(item)
        }

        hotkeyManager.onOpenPanel = { [weak self] in self?.onTogglePanel?() }
        hotkeyManager.onOpenSettings = { [weak self] in self?.onOpenSettings?() }
        hotkeyManager.onQueueNext = { [weak self] in self?.pasteNextInQueue() }

        reloadAll()
    }

    public func startServices() {
        runRetention()
        monitor.start()
        hotkeyManager.install(openPanelCombo: settings.panelHotkey)
    }

    public func stopServices() {
        monitor.stop()
    }

    public func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        var copy = settings
        mutate(&copy)
        let normalized = copy.normalized()
        let pollingChanged = normalized.pollingIntervalMs != settings.pollingIntervalMs
        let hotkeyChanged = normalized.panelHotkey != settings.panelHotkey
        let loginChanged = normalized.launchAtLogin != settings.launchAtLogin
        let spotlightChanged = normalized.enableSpotlightIndex != settings.enableSpotlightIndex

        settings = normalized
        settingsStore.save(normalized)

        if pollingChanged { monitor.restartWithUpdatedInterval() }
        if hotkeyChanged { hotkeyManager.registerOpenPanel(normalized.panelHotkey) }
        if loginChanged { LaunchAtLoginService.setEnabled(normalized.launchAtLogin) }
        if spotlightChanged { SpotlightIndexer.reindexAll(from: store, enabled: normalized.enableSpotlightIndex) }

        onSettingsChanged?(normalized)
        onMenuBarNeedsRefresh?()
    }

    public func reloadAll() {
        pinboards = (try? store.fetchPinboards()) ?? []
        snippets = (try? store.fetchSnippets()) ?? []
        refreshItems()
        refreshMetadata()
    }

    public func refreshItems() {
        var query = ClipQuery(
            searchText: searchText.isEmpty ? nil : searchText,
            type: selectedChip.clipType,
            sourceAppBundleID: selectedSourceApp,
            pinboardID: selectedPinboardID,
            pinnedOnly: selectedChip == .pinned,
            since: selectedDateRange.startDate,
            limit: 250
        )
        // Text chip matches both plain text and rich text.
        if selectedChip == .text {
            query.type = nil
            let all = (try? store.fetchItems(filter: query)) ?? []
            items = all.filter { $0.type == .text || $0.type == .richText }
        } else {
            items = (try? store.fetchItems(filter: query)) ?? []
        }
        selectedIndex = min(selectedIndex, max(0, items.count - 1))
    }

    public func refreshMetadata() {
        recentFive = (try? store.fetchItems(filter: ClipQuery(limit: 5))) ?? []
        storageStats = try? store.storageStats()
        usageStats = settings.enableUsageStats ? (try? UsageStatsService.compute(from: store)) : nil
        sourceApps = storageStats?.byApp ?? []
        onMenuBarNeedsRefresh?()
    }

    public func resetFilters() {
        searchText = ""
        selectedChip = .all
        selectedPinboardID = nil
        selectedSourceApp = nil
        selectedDateRange = .any
    }

    public var hasActiveFilters: Bool {
        !searchText.isEmpty || selectedChip != .all || selectedPinboardID != nil || selectedSourceApp != nil || selectedDateRange != .any
    }

    public var selectedItem: ClipItem? {
        guard items.indices.contains(selectedIndex) else { return nil }
        return items[selectedIndex]
    }

    public func moveSelection(by delta: Int) {
        guard !items.isEmpty else { return }
        selectedIndex = max(0, min(items.count - 1, selectedIndex + delta))
    }

    public func prepareForPanelOpen(preserveSelection: Bool = false) {
        if !preserveSelection {
            selectedIndex = 0
        }
        statusMessage = nil
        showActionMenu = false
        panelOpenCount += 1
        runRetention()
    }

    // MARK: - Paste & Actions

    public func pasteSelected(mode: PasteMode = .standard) {
        guard let item = selectedItem else { return }
        paste(item, mode: mode)
    }

    public func quickPaste(oneBasedIndex: Int) {
        let idx = oneBasedIndex - 1
        guard items.indices.contains(idx) else { return }
        paste(items[idx], mode: .standard)
    }

    public func paste(_ item: ClipItem, mode: PasteMode = .standard) {
        // Close immediately before synthesizing Cmd+V so the panel never swallows the paste keystroke.
        onClosePanel?(true)
        let activeSettings = settings
        let executePaste: @MainActor () -> Void = { [weak self] in
            guard let self else { return }
            let result = self.pasteEngine.paste(item, mode: mode, settings: activeSettings)
            if activeSettings.playSounds {
                NSSound(named: "Tink")?.play()
            }
            if result == .copiedAccessibilityMissing {
                self.statusMessage = "Copied — enable Accessibility in Settings for auto-paste."
            }
            self.refreshItems()
            self.refreshMetadata()
        }
        if activeSettings.autoPaste {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(40))
                executePaste()
            }
        } else {
            executePaste()
        }
    }

    public func pasteSnippet(_ snippet: Snippet, mode: PasteMode = .plainText) {
        onClosePanel?(true)
        let activeSettings = settings
        let executePaste: @MainActor () -> Void = { [weak self] in
            guard let self else { return }
            _ = self.pasteEngine.pasteText(snippet.body, mode: mode, settings: activeSettings)
            if activeSettings.playSounds {
                NSSound(named: "Tink")?.play()
            }
        }
        if activeSettings.autoPaste {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(40))
                executePaste()
            }
        } else {
            executePaste()
        }
    }

    public func togglePin(_ item: ClipItem) {
        var copy = item
        copy.isPinned.toggle()
        if !copy.isPinned { copy.pinboardID = nil }
        try? store.updateItem(copy)
        refreshItems()
        refreshMetadata()
    }

    public func moveItem(_ item: ClipItem, toPinboard pinboardID: UUID?) {
        var copy = item
        copy.pinboardID = pinboardID
        if pinboardID != nil { copy.isPinned = true }
        try? store.updateItem(copy)
        refreshItems()
        refreshMetadata()
    }

    public func saveEditedItem(_ item: ClipItem, newText: String?, newTitle: String?) {
        var copy = item
        if let newText {
            let capped = ContentUtils.truncateUTF8(newText)
            copy.contentText = capped
            copy.preview = copy.isSensitive
                ? SensitiveDetector.mask(capped, kind: SensitiveDetector.detect(capped))
                : ContentUtils.makePreview(from: capped)
            copy.contentHash = ContentUtils.sha256(capped)
        }
        let trimmedTitle = newTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.customTitle = (trimmedTitle?.isEmpty == false) ? trimmedTitle : nil
        try? store.updateItem(copy)
        previewItem = nil
        refreshItems()
        refreshMetadata()
    }

    public func deleteItem(_ item: ClipItem) {
        try? store.deleteItem(id: item.id)
        SpotlightIndexer.remove(id: item.id)
        faviconCache.removeValue(forKey: item.id)
        if previewItem?.id == item.id { previewItem = nil }
        refreshItems()
        refreshMetadata()
    }

    // MARK: - v1.1 Smart Actions, Paste as File, OCR & Link Previews

    public func applySmartAction(_ action: SmartAction, to item: ClipItem) {
        guard let text = item.contentText,
              let transformed = SmartActions.apply(action, to: text)
        else { return }
        onClosePanel?(true)
        let activeSettings = settings
        let run: @MainActor () -> Void = { [weak self] in
            guard let self else { return }
            _ = self.pasteEngine.pasteText(transformed, mode: .plainText, settings: activeSettings)
            self.statusMessage = "\(action.title) ready."
        }
        if activeSettings.autoPaste {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(40))
                run()
            }
        } else {
            run()
        }
    }

    public func pasteAsFile(_ item: ClipItem) {
        onClosePanel?(true)
        let activeSettings = settings
        let run: @MainActor () -> Void = { [weak self] in
            guard let self else { return }
            do {
                let (url, _) = try self.pasteEngine.pasteAsFile(item, settings: activeSettings)
                self.statusMessage = "Copied as file: \(url.lastPathComponent)"
            } catch {
                self.statusMessage = error.localizedDescription
            }
        }
        if activeSettings.autoPaste {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(40))
                run()
            }
        } else {
            run()
        }
    }

    public func copyPlainText(_ text: String) {
        var copyOnly = settings
        copyOnly.autoPaste = false
        _ = pasteEngine.pasteText(text, mode: .plainText, settings: copyOnly)
        statusMessage = "Copied to clipboard."
    }

    public func runOCR(for item: ClipItem) {
        guard item.type == .image,
              let path = item.filePath,
              let url = store.attachmentURL(for: path)
        else { return }

        Task { @MainActor [weak self] in
            guard let self else { return }
            guard let recognized = await OCRService.recognizeText(at: url), !recognized.isEmpty else { return }
            guard var latest = try? self.store.fetchItem(id: item.id) else { return }
            latest.ocrText = recognized
            try? self.store.updateItem(latest)
            SpotlightIndexer.index(item: latest, enabled: self.settings.enableSpotlightIndex)
            if self.previewItem?.id == latest.id {
                self.previewItem = latest
            }
            self.refreshItems()
        }
    }

    private func fetchLinkMetadataIfEnabled(for item: ClipItem) {
        guard settings.enableLinkPreviews,
              item.type == .link,
              !item.isSensitive,
              let raw = item.contentText,
              let url = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines))
        else { return }

        Task { @MainActor [weak self] in
            guard let self, let meta = await LinkMetadataService.fetch(for: url) else { return }
            if let title = meta.title, var latest = try? self.store.fetchItem(id: item.id), latest.customTitle == nil {
                latest.customTitle = title
                try? self.store.updateItem(latest)
                SpotlightIndexer.index(item: latest, enabled: self.settings.enableSpotlightIndex)
                self.refreshItems()
            }
            if let iconURL = meta.faviconURL, LinkMetadataService.isSafeRemoteURL(iconURL) {
                var req = URLRequest(url: iconURL)
                req.timeoutInterval = 3.0
                if let (data, _) = try? await URLSession.shared.data(for: req),
                   data.count <= 131_072,
                   let img = NSImage(data: data) {
                    if self.faviconCache.count >= 200 {
                        self.faviconCache.removeAll(keepingCapacity: true)
                    }
                    self.faviconCache[item.id] = img
                }
            }
        }
    }

    public func selectItemByID(_ id: UUID) {
        resetFilters()
        activeTab = .history
        if let idx = items.firstIndex(where: { $0.id == id }) {
            selectedIndex = idx
            previewItem = items[idx]
        }
    }

    // MARK: - Pause, Ignore Next Copy & Queue

    public func togglePause() {
        isPaused.toggle()
        monitor.processor.isPaused = isPaused
        onMenuBarNeedsRefresh?()
    }

    public func triggerIgnoreNextCopy() {
        ignoreNextCopy = true
        monitor.processor.ignoreNextCopy = true
        statusMessage = "Next copy will be ignored."
        onMenuBarNeedsRefresh?()
    }

    public func toggleQueueMode() {
        queueActive.toggle()
        pasteQueue.isActive = queueActive
        if queueActive {
            stageNextQueueItemOnClipboard()
        }
        onMenuBarNeedsRefresh?()
    }

    public func enqueue(_ item: ClipItem) {
        pasteQueue.enqueue(item: item)
        if !queueActive {
            queueActive = true
            pasteQueue.isActive = true
        }
        syncQueueUI()
        if pasteQueue.remainingCount == 1 {
            stageNextQueueItemOnClipboard()
        }
    }

    public func splitIntoQueue(_ text: String, delimiter: QueueSplitDelimiter) {
        let count = pasteQueue.splitAndEnqueue(text, delimiter: delimiter)
        guard count > 0 else { return }
        queueActive = true
        pasteQueue.isActive = true
        syncQueueUI()
        stageNextQueueItemOnClipboard()
        activeTab = .queue
        statusMessage = "Added \(count) items to Queue."
    }

    public func pasteNextInQueue() {
        guard let next = pasteQueue.dequeueNext() else {
            queueActive = false
            pasteQueue.isActive = false
            syncQueueUI()
            return
        }
        syncQueueUI()
        if let item = next.sourceItem {
            _ = pasteEngine.paste(item, mode: .standard, settings: settings)
        } else {
            _ = pasteEngine.pasteText(next.text, mode: .plainText, settings: settings)
        }
        if pasteQueue.remainingCount == 0 {
            queueActive = false
            pasteQueue.isActive = false
            syncQueueUI()
        } else {
            // Re-stage the new head after the synthetic ⌘V has been delivered, so a manual ⌘V never repeats the item just pasted.
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(150))
                self?.stageNextQueueItemOnClipboard()
            }
        }
    }

    public func removeFromQueue(id: UUID) {
        pasteQueue.remove(id: id)
        syncQueueUI()
    }

    public func clearQueue() {
        pasteQueue.clear()
        queueActive = false
        pasteQueue.isActive = false
        syncQueueUI()
    }

    private func stageNextQueueItemOnClipboard() {
        // Pre-stages the head of the queue on NSPasteboard so Cmd+V works with zero Accessibility permission.
        guard let next = pasteQueue.peekNext() else { return }
        var copyOnly = settings
        copyOnly.autoPaste = false
        if let item = next.sourceItem {
            _ = pasteEngine.paste(item, mode: .standard, settings: copyOnly)
        } else {
            _ = pasteEngine.pasteText(next.text, mode: .plainText, settings: copyOnly)
        }
    }

    private func syncQueueUI() {
        queueEntries = pasteQueue.items
        onMenuBarNeedsRefresh?()
    }

    private func handleCapturedItem(_ item: ClipItem) {
        ignoreNextCopy = monitor.processor.ignoreNextCopy
        if queueActive {
            pasteQueue.enqueue(item: item)
            syncQueueUI()
        }
        SpotlightIndexer.index(item: item, enabled: settings.enableSpotlightIndex)
        if settings.enableOCR && item.type == .image && item.ocrText == nil {
            runOCR(for: item)
        }
        if settings.enableLinkPreviews && item.type == .link {
            fetchLinkMetadataIfEnabled(for: item)
        }
        refreshItems()
        refreshMetadata()
    }

    // MARK: - Pinboards, Snippets, Limits & Clear

    public func savePinboard(_ pinboard: Pinboard) {
        try? store.savePinboard(pinboard)
        pinboards = (try? store.fetchPinboards()) ?? []
    }

    public func deletePinboard(id: UUID) {
        try? store.deletePinboard(id: id)
        if selectedPinboardID == id { selectedPinboardID = nil }
        pinboards = (try? store.fetchPinboards()) ?? []
        refreshItems()
    }

    public func saveSnippet(_ snippet: Snippet) {
        try? store.saveSnippet(snippet)
        snippets = (try? store.fetchSnippets()) ?? []
    }

    public func deleteSnippet(id: UUID) {
        try? store.deleteSnippet(id: id)
        snippets = (try? store.fetchSnippets()) ?? []
    }

    public func clearUnpinned() {
        try? store.clearUnpinned()
        SpotlightIndexer.reindexAll(from: store, enabled: settings.enableSpotlightIndex)
        reloadAll()
    }

    public func clearAll() {
        try? store.clearAll()
        SpotlightIndexer.removeAll()
        faviconCache.removeAll()
        reloadAll()
    }

    public func deleteByApp(_ bundleID: String) {
        _ = try? store.deleteItems(sourceAppBundleID: bundleID)
        reloadAll()
    }

    public func deleteByType(_ type: ClipItemType) {
        _ = try? store.deleteItems(type: type)
        reloadAll()
    }

    public func deleteOlderThan(days: Int) {
        _ = try? store.deleteItems(olderThanDays: days)
        reloadAll()
    }

    public func runRetention() {
        _ = try? store.enforceRetention(maxItems: settings.maxItems, retentionDays: settings.retentionDays)
        refreshItems()
        refreshMetadata()
    }

    // MARK: - Diagnostics & URL Commands

    public func diagnosticChecks() -> [DiagnosticCheck] {
        DiagnosticsService.evaluate(
            captureRunning: monitor.isRunning,
            isPaused: isPaused,
            accessibilityGranted: AccessibilityPermission.isGranted(),
            autoPasteEnabled: settings.autoPaste,
            hotkeyCombo: settings.panelHotkey,
            hotkeyRegistered: hotkeyManager.openPanelRegistered,
            signatureChanged: signatureChangedOnLaunch,
            secureInputActive: DiagnosticsService.isSecureInputActive(),
            storageItemCount: (try? store.itemCount()) ?? 0
        )
    }

    public func copyDiagnosticsReport() {
        let report = DiagnosticsService.formatReport(checks: diagnosticChecks(), mode: settings.mode)
        var copyOnly = settings
        copyOnly.autoPaste = false
        _ = pasteEngine.pasteText(report, mode: .plainText, settings: copyOnly)
    }

    public func handleURLCommand(_ command: ClipDockURLCommand) {
        switch command {
        case .open:
            onOpenPanel?()
        case .toggle:
            onTogglePanel?()
        case .queue:
            toggleQueueMode()
            activeTab = .queue
            onOpenPanel?()
        case .pause:
            togglePause()
        case .settings:
            onOpenSettings?()
        }
    }
}
