import AppKit
import ClipDockCore
import ClipDockUI
import CoreSpotlight
import SwiftUI

@main
struct ClipDockApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settingsStore = SettingsStore()
    private var controller: ClipDockController?
    private var floatingPanel: FloatingPanel?
    private var menuBar: MenuBarController?
    private var settingsWindow: NSWindow?
    private var onboardingWindow: NSWindow?
    private var fixItWindow: NSWindow?
    private var retentionTimer: Timer?
    private var isAuthenticatingTouchID = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        let settings = settingsStore.load()
        applyAppAppearance(settings.appearance)

        let customDir = settings.customStoragePath.map { URL(fileURLWithPath: $0, isDirectory: true) }
        let store: ClipStore
        do {
            store = try ClipStore(directory: customDir)
        } catch {
            NSLog("ClipDock failed to open custom storage, falling back to default: \(error.localizedDescription)")
            guard let fallback = try? ClipStore() else { return }
            store = fallback
        }

        let ctrl = ClipDockController(store: store, settingsStore: settingsStore)
        self.controller = ctrl

        let panel = FloatingPanel(rootView: QuickPanelView(controller: ctrl))
        panel.onDismiss = { [weak self] in
            self?.closePanel()
        }
        panel.applyPrivacyAndAppearance(settings: ctrl.settings)
        self.floatingPanel = panel

        ctrl.onOpenPanel = { [weak self] in self?.openPanel() }
        ctrl.onClosePanel = { [weak self] immediate in self?.closePanel(immediate: immediate) }
        ctrl.onTogglePanel = { [weak self] in self?.togglePanel() }
        ctrl.onOpenSettings = { [weak self] in self?.openSettings() }
        ctrl.onOpenFixIt = { [weak self] in self?.openFixIt() }
        ctrl.onOpenOnboarding = { [weak self] in self?.openOnboarding() }
        ctrl.onSettingsChanged = { [weak self] newSettings in
            self?.applyAppAppearance(newSettings.appearance)
            self?.floatingPanel?.applyPrivacyAndAppearance(settings: newSettings)
            self?.menuBar?.refresh()
        }
        ctrl.onMenuBarNeedsRefresh = { [weak self] in
            self?.menuBar?.refresh()
        }

        self.menuBar = MenuBarController(
            controller: ctrl,
            onLeftClick: { [weak self] in self?.togglePanel() },
            onOpenSettings: { [weak self] in self?.openSettings() },
            onOpenFixIt: { [weak self] in self?.openFixIt() },
            onCheckUpdates: { [weak self] in self?.showUpdatesInfo() }
        )

        ctrl.startServices()
        startRetentionScheduler()

        if !ctrl.settings.hasCompletedOnboarding {
            openOnboarding()
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let controller else { return }
        for url in urls {
            if let command = URLSchemeRouter.parse(url) {
                controller.handleURLCommand(command)
            }
        }
    }

    /// Deep-opens a clip when the user clicks a ClipDock result in macOS Spotlight.
    func application(
        _ application: NSApplication,
        continue userActivity: NSUserActivity,
        restorationHandler: @escaping ([any NSUserActivityRestoring]) -> Void
    ) -> Bool {
        guard userActivity.activityType == CSSearchableItemActionType,
              let idString = userActivity.userInfo?[CSSearchableItemActivityIdentifier] as? String,
              let clipID = UUID(uuidString: idString),
              let controller
        else { return false }

        controller.selectItemByID(clipID)
        openPanel(preserveSelection: true)
        return true
    }

    /// Reopening ClipDock from Finder/Spotlight opens Settings so users with hidden menu bar icons are never locked out.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        retentionTimer?.invalidate()
        controller?.stopServices()
        if settingsStore.load().clearOnQuit {
            controller?.clearAll()
        }
    }

    // MARK: - Panel & Windows

    private func togglePanel() {
        guard let panel = floatingPanel else { return }
        if panel.isVisible {
            closePanel()
        } else {
            openPanel()
        }
    }

    private func openPanel(preserveSelection: Bool = false) {
        guard let controller, let panel = floatingPanel else { return }
        if controller.settings.touchIDLock {
            guard !isAuthenticatingTouchID else { return }
            isAuthenticatingTouchID = true
            Task { @MainActor in
                let ok = await TouchIDAuthenticator.authenticate()
                self.isAuthenticatingTouchID = false
                guard ok else { return }
                controller.prepareForPanelOpen(preserveSelection: preserveSelection)
                panel.present(settings: controller.settings)
            }
        } else {
            controller.prepareForPanelOpen(preserveSelection: preserveSelection)
            panel.present(settings: controller.settings)
        }
    }

    private func closePanel(immediate: Bool = false) {
        guard let controller, let panel = floatingPanel else { return }
        controller.showActionMenu = false
        panel.dismiss(settings: controller.settings, immediate: immediate)
    }

    private func openSettings() {
        guard let controller else { return }
        closePanel()
        if settingsWindow == nil {
            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 620, height: 500),
                styleMask: [.titled, .closable, .miniaturizable],
                backing: .buffered,
                defer: false
            )
            win.title = "ClipDock Settings"
            win.isReleasedWhenClosed = false
            win.contentView = NSHostingView(rootView: SettingsView(controller: controller))
            win.center()
            settingsWindow = win
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    private func openFixIt() {
        guard let controller else { return }
        closePanel()
        if fixItWindow == nil {
            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 540, height: 420),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            win.title = "ClipDock — Fix-it Diagnostics"
            win.isReleasedWhenClosed = false
            win.contentView = NSHostingView(rootView: FixItView(controller: controller))
            win.center()
            fixItWindow = win
        }
        NSApp.activate(ignoringOtherApps: true)
        fixItWindow?.makeKeyAndOrderFront(nil)
    }

    private func openOnboarding() {
        guard let controller else { return }
        if onboardingWindow == nil {
            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 500, height: 420),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            win.title = "Welcome to ClipDock"
            win.isReleasedWhenClosed = false
            win.contentView = NSHostingView(rootView: OnboardingView(controller: controller) { [weak self] in
                self?.onboardingWindow?.close()
            })
            win.center()
            onboardingWindow = win
        }
        NSApp.activate(ignoringOtherApps: true)
        onboardingWindow?.makeKeyAndOrderFront(nil)
    }

    private func showUpdatesInfo() {
        let alert = NSAlert()
        alert.messageText = "Automatic Update Checks Are Off"
        alert.informativeText = "ClipDock v1 makes zero background network calls by default. When Sparkle updates are enabled in a signed release build, you can check for new versions here."
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    private func applyAppAppearance(_ appearance: AppAppearance) {
        switch appearance {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    private func startRetentionScheduler() {
        // Sweep every 5 minutes so short sensitive auto-expiries (e.g. 10 min) and daily limits stay enforced.
        retentionTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.controller?.runRetention()
            }
        }
    }
}
