import Foundation

public enum ClipItemType: String, Codable, CaseIterable, Sendable {
    case text
    case richText
    case link
    case image
    case file
    case color
    case code
}

public struct ClipItem: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var type: ClipItemType
    public var contentText: String?
    public var contentData: Data?
    public var filePath: String?
    public var ocrText: String?
    public var customTitle: String?
    public var preview: String
    public var sourceAppBundleID: String?
    public var sourceAppName: String?
    public var sourceContext: String?
    public var createdAt: Date
    public var lastUsedAt: Date
    public var useCount: Int
    public var isPinned: Bool
    public var pinboardID: UUID?
    public var isSensitive: Bool
    public var expiresAt: Date?
    public var contentHash: String

    enum CodingKeys: String, CodingKey {
        case id, type, contentText, contentData, filePath, ocrText, customTitle
        case preview, sourceAppBundleID, sourceAppName, sourceContext
        case createdAt, lastUsedAt, useCount, isPinned, pinboardID
        case isSensitive, expiresAt
        case contentHash = "hash"
    }

    public init(
        id: UUID = UUID(),
        type: ClipItemType,
        contentText: String? = nil,
        contentData: Data? = nil,
        filePath: String? = nil,
        ocrText: String? = nil,
        customTitle: String? = nil,
        preview: String,
        sourceAppBundleID: String? = nil,
        sourceAppName: String? = nil,
        sourceContext: String? = nil,
        createdAt: Date = Date(),
        lastUsedAt: Date? = nil,
        useCount: Int = 1,
        isPinned: Bool = false,
        pinboardID: UUID? = nil,
        isSensitive: Bool = false,
        expiresAt: Date? = nil,
        contentHash: String
    ) {
        self.id = id
        self.type = type
        self.contentText = contentText
        self.contentData = contentData
        self.filePath = filePath
        self.ocrText = ocrText
        self.customTitle = customTitle
        self.preview = preview
        self.sourceAppBundleID = sourceAppBundleID
        self.sourceAppName = sourceAppName
        self.sourceContext = sourceContext
        self.createdAt = createdAt
        self.lastUsedAt = lastUsedAt ?? createdAt
        self.useCount = useCount
        self.isPinned = isPinned
        self.pinboardID = pinboardID
        self.isSensitive = isSensitive
        self.expiresAt = expiresAt
        self.contentHash = contentHash
    }
}

public struct Pinboard: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var colorHex: String
    public var sortOrder: Int

    public init(
        id: UUID = UUID(),
        name: String,
        colorHex: String = "#3B6CF6",
        sortOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.sortOrder = sortOrder
    }
}

public struct Snippet: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var body: String
    public var abbreviation: String?
    public var pinboardID: UUID?

    public init(
        id: UUID = UUID(),
        title: String,
        body: String,
        abbreviation: String? = nil,
        pinboardID: UUID? = nil
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.abbreviation = abbreviation
        self.pinboardID = pinboardID
    }
}

public struct ClipQuery: Sendable {
    public var searchText: String?
    public var type: ClipItemType?
    public var sourceAppBundleID: String?
    public var pinboardID: UUID?
    public var pinnedOnly: Bool
    public var since: Date?
    public var limit: Int?

    public init(
        searchText: String? = nil,
        type: ClipItemType? = nil,
        sourceAppBundleID: String? = nil,
        pinboardID: UUID? = nil,
        pinnedOnly: Bool = false,
        since: Date? = nil,
        limit: Int? = nil
    ) {
        self.searchText = searchText
        self.type = type
        self.sourceAppBundleID = sourceAppBundleID
        self.pinboardID = pinboardID
        self.pinnedOnly = pinnedOnly
        self.since = since
        self.limit = limit
    }
}

public enum AppMode: String, Codable, CaseIterable, Sendable {
    case simple
    case power
}

public enum AppAppearance: String, Codable, CaseIterable, Sendable {
    case system
    case light
    case dark
}

public enum PanelLayout: String, Codable, CaseIterable, Sendable {
    case centeredList
    case bottomCards
}

public enum PanelPosition: String, Codable, CaseIterable, Sendable {
    case cursor
    case center
}

public struct AppSettings: Codable, Equatable, Sendable {
    public static let minSensitiveExpiryMinutes = 10
    public static let maxSensitiveExpiryMinutes = 7 * 24 * 60 // 7 days
    public static let minPollingIntervalMs = 100
    public static let maxPollingIntervalMs = 2000

    public static let defaultIgnoredApps: [String] = [
        "com.1password.1password",
        "com.agilebits.onepassword7",
        "com.bitwarden.desktop",
        "com.apple.keychainaccess",
        "com.lastpass.LastPass",
        "com.dashlane.Dashlane",
        "org.keepassxc.keepassxc",
    ]

    public var mode: AppMode
    public var maxItems: Int
    public var retentionDays: Int
    public var maxImageSizeMB: Int
    public var pollingIntervalMs: Int
    public var ignoredApps: [String]
    public var ignoredPasteboardTypes: [String]
    public var ignoreUniversalClipboard: Bool
    public var clearOnQuit: Bool
    public var autoPaste: Bool
    public var plainTextDefault: Bool
    public var touchIDLock: Bool
    public var hideOnScreenShare: Bool
    public var windowAwarePause: Bool
    public var sensitiveExpiryMinutes: Int
    public var appearance: AppAppearance
    public var launchAtLogin: Bool
    public var hideMenuBarIcon: Bool
    public var panelLayout: PanelLayout
    public var panelPosition: PanelPosition
    public var compactRows: Bool
    public var openWithoutAnimation: Bool
    public var playSounds: Bool
    public var customStoragePath: String?
    public var hasCompletedOnboarding: Bool
    public var language: String
    public var panelHotkey: HotkeyCombo
    // v1.1 Smart Pack feature toggles (every feature behind a toggle per PRD)
    public var enableOCR: Bool
    public var enableLinkPreviews: Bool
    public var enableCalculator: Bool
    public var enableSpotlightIndex: Bool
    public var enableIDEAnchor: Bool
    public var enableUsageStats: Bool

    public init(
        mode: AppMode = .simple,
        maxItems: Int = 200,
        retentionDays: Int = 7,
        maxImageSizeMB: Int = 10,
        pollingIntervalMs: Int = 400,
        ignoredApps: [String] = AppSettings.defaultIgnoredApps,
        ignoredPasteboardTypes: [String] = [],
        ignoreUniversalClipboard: Bool = false,
        clearOnQuit: Bool = false,
        autoPaste: Bool = false,
        plainTextDefault: Bool = false,
        touchIDLock: Bool = false,
        hideOnScreenShare: Bool = false,
        windowAwarePause: Bool = false,
        sensitiveExpiryMinutes: Int = 30,
        appearance: AppAppearance = .system,
        launchAtLogin: Bool = false,
        hideMenuBarIcon: Bool = false,
        panelLayout: PanelLayout = .centeredList,
        panelPosition: PanelPosition = .cursor,
        compactRows: Bool = false,
        openWithoutAnimation: Bool = false,
        playSounds: Bool = false,
        customStoragePath: String? = nil,
        hasCompletedOnboarding: Bool = false,
        language: String = "en",
        panelHotkey: HotkeyCombo = .defaultOpenPanel,
        enableOCR: Bool = false,
        enableLinkPreviews: Bool = false,
        enableCalculator: Bool = true,
        enableSpotlightIndex: Bool = false,
        enableIDEAnchor: Bool = true,
        enableUsageStats: Bool = true
    ) {
        self.mode = mode
        self.maxItems = maxItems
        self.retentionDays = retentionDays
        self.maxImageSizeMB = maxImageSizeMB
        self.pollingIntervalMs = pollingIntervalMs
        self.ignoredApps = ignoredApps
        self.ignoredPasteboardTypes = ignoredPasteboardTypes
        self.ignoreUniversalClipboard = ignoreUniversalClipboard
        self.clearOnQuit = clearOnQuit
        self.autoPaste = autoPaste
        self.plainTextDefault = plainTextDefault
        self.touchIDLock = touchIDLock
        self.hideOnScreenShare = hideOnScreenShare
        self.windowAwarePause = windowAwarePause
        self.sensitiveExpiryMinutes = sensitiveExpiryMinutes
        self.appearance = appearance
        self.launchAtLogin = launchAtLogin
        self.hideMenuBarIcon = hideMenuBarIcon
        self.panelLayout = panelLayout
        self.panelPosition = panelPosition
        self.compactRows = compactRows
        self.openWithoutAnimation = openWithoutAnimation
        self.playSounds = playSounds
        self.customStoragePath = customStoragePath
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.language = language
        self.panelHotkey = panelHotkey
        self.enableOCR = enableOCR
        self.enableLinkPreviews = enableLinkPreviews
        self.enableCalculator = enableCalculator
        self.enableSpotlightIndex = enableSpotlightIndex
        self.enableIDEAnchor = enableIDEAnchor
        self.enableUsageStats = enableUsageStats
    }

    /// Forward/backward-compatible decoding so adding settings in future releases never resets user preferences.
    public init(from decoder: Decoder) throws {
        let defaults = AppSettings()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.mode = try c.decodeIfPresent(AppMode.self, forKey: .mode) ?? defaults.mode
        self.maxItems = try c.decodeIfPresent(Int.self, forKey: .maxItems) ?? defaults.maxItems
        self.retentionDays = try c.decodeIfPresent(Int.self, forKey: .retentionDays) ?? defaults.retentionDays
        self.maxImageSizeMB = try c.decodeIfPresent(Int.self, forKey: .maxImageSizeMB) ?? defaults.maxImageSizeMB
        self.pollingIntervalMs = try c.decodeIfPresent(Int.self, forKey: .pollingIntervalMs) ?? defaults.pollingIntervalMs
        self.ignoredApps = try c.decodeIfPresent([String].self, forKey: .ignoredApps) ?? defaults.ignoredApps
        self.ignoredPasteboardTypes = try c.decodeIfPresent([String].self, forKey: .ignoredPasteboardTypes) ?? defaults.ignoredPasteboardTypes
        self.ignoreUniversalClipboard = try c.decodeIfPresent(Bool.self, forKey: .ignoreUniversalClipboard) ?? defaults.ignoreUniversalClipboard
        self.clearOnQuit = try c.decodeIfPresent(Bool.self, forKey: .clearOnQuit) ?? defaults.clearOnQuit
        self.autoPaste = try c.decodeIfPresent(Bool.self, forKey: .autoPaste) ?? defaults.autoPaste
        self.plainTextDefault = try c.decodeIfPresent(Bool.self, forKey: .plainTextDefault) ?? defaults.plainTextDefault
        self.touchIDLock = try c.decodeIfPresent(Bool.self, forKey: .touchIDLock) ?? defaults.touchIDLock
        self.hideOnScreenShare = try c.decodeIfPresent(Bool.self, forKey: .hideOnScreenShare) ?? defaults.hideOnScreenShare
        self.windowAwarePause = try c.decodeIfPresent(Bool.self, forKey: .windowAwarePause) ?? defaults.windowAwarePause
        self.sensitiveExpiryMinutes = try c.decodeIfPresent(Int.self, forKey: .sensitiveExpiryMinutes) ?? defaults.sensitiveExpiryMinutes
        self.appearance = try c.decodeIfPresent(AppAppearance.self, forKey: .appearance) ?? defaults.appearance
        self.launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? defaults.launchAtLogin
        self.hideMenuBarIcon = try c.decodeIfPresent(Bool.self, forKey: .hideMenuBarIcon) ?? defaults.hideMenuBarIcon
        self.panelLayout = try c.decodeIfPresent(PanelLayout.self, forKey: .panelLayout) ?? defaults.panelLayout
        self.panelPosition = try c.decodeIfPresent(PanelPosition.self, forKey: .panelPosition) ?? defaults.panelPosition
        self.compactRows = try c.decodeIfPresent(Bool.self, forKey: .compactRows) ?? defaults.compactRows
        self.openWithoutAnimation = try c.decodeIfPresent(Bool.self, forKey: .openWithoutAnimation) ?? defaults.openWithoutAnimation
        self.playSounds = try c.decodeIfPresent(Bool.self, forKey: .playSounds) ?? defaults.playSounds
        self.customStoragePath = try c.decodeIfPresent(String.self, forKey: .customStoragePath)
        self.hasCompletedOnboarding = try c.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? defaults.hasCompletedOnboarding
        self.language = try c.decodeIfPresent(String.self, forKey: .language) ?? defaults.language
        self.panelHotkey = try c.decodeIfPresent(HotkeyCombo.self, forKey: .panelHotkey) ?? defaults.panelHotkey
        self.enableOCR = try c.decodeIfPresent(Bool.self, forKey: .enableOCR) ?? defaults.enableOCR
        self.enableLinkPreviews = try c.decodeIfPresent(Bool.self, forKey: .enableLinkPreviews) ?? defaults.enableLinkPreviews
        self.enableCalculator = try c.decodeIfPresent(Bool.self, forKey: .enableCalculator) ?? defaults.enableCalculator
        self.enableSpotlightIndex = try c.decodeIfPresent(Bool.self, forKey: .enableSpotlightIndex) ?? defaults.enableSpotlightIndex
        self.enableIDEAnchor = try c.decodeIfPresent(Bool.self, forKey: .enableIDEAnchor) ?? defaults.enableIDEAnchor
        self.enableUsageStats = try c.decodeIfPresent(Bool.self, forKey: .enableUsageStats) ?? defaults.enableUsageStats
    }

    public func normalized() -> AppSettings {
        var copy = self
        copy.maxItems = max(10, copy.maxItems)
        copy.retentionDays = max(1, copy.retentionDays)
        copy.maxImageSizeMB = max(1, copy.maxImageSizeMB)
        copy.pollingIntervalMs = min(max(copy.pollingIntervalMs, Self.minPollingIntervalMs), Self.maxPollingIntervalMs)
        copy.sensitiveExpiryMinutes = min(
            max(copy.sensitiveExpiryMinutes, Self.minSensitiveExpiryMinutes),
            Self.maxSensitiveExpiryMinutes
        )
        return copy
    }
}
