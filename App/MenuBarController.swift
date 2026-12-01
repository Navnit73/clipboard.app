import AppKit
import ClipDockCore
import ClipDockUI

@MainActor
final class MenuBarController: NSObject {
    private let controller: ClipDockController
    private let statusItem: NSStatusItem
    private let onLeftClick: () -> Void
    private let onOpenSettings: () -> Void
    private let onOpenFixIt: () -> Void
    private let onCheckUpdates: () -> Void

    init(
        controller: ClipDockController,
        onLeftClick: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void,
        onOpenFixIt: @escaping () -> Void,
        onCheckUpdates: @escaping () -> Void
    ) {
        self.controller = controller
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        self.onLeftClick = onLeftClick
        self.onOpenSettings = onOpenSettings
        self.onOpenFixIt = onOpenFixIt
        self.onCheckUpdates = onCheckUpdates
        super.init()

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(handleStatusClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        refresh()
    }

    func refresh() {
        statusItem.isVisible = !controller.settings.hideMenuBarIcon
        guard let button = statusItem.button else { return }
        button.image = Self.makeStatusIcon(isPaused: controller.isPaused)
        button.toolTip = controller.isPaused
            ? "ClipDock (Paused) — Click to open, Option-click to ignore next copy, Right-click for menu"
            : "ClipDock — Click to open, Option-click to ignore next copy, Right-click for menu"
    }

    @objc private func handleStatusClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            onLeftClick()
            return
        }

        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            showContextMenu()
        } else if event.modifierFlags.contains(.option) {
            controller.triggerIgnoreNextCopy()
        } else {
            onLeftClick()
        }
    }

    private func showContextMenu() {
        let menu = NSMenu()

        let openItem = NSMenuItem(
            title: "Open ClipDock (\(controller.settings.panelHotkey.displayString))",
            action: #selector(openPanelAction),
            keyEquivalent: ""
        )
        openItem.target = self
        menu.addItem(openItem)

        let pauseTitle = controller.isPaused ? "Resume Capture" : "Pause Capture"
        let pauseItem = NSMenuItem(title: pauseTitle, action: #selector(togglePauseAction), keyEquivalent: "")
        pauseItem.target = self
        menu.addItem(pauseItem)

        let ignoreItem = NSMenuItem(
            title: controller.ignoreNextCopy ? "Ignoring Next Copy…" : "Ignore Next Copy",
            action: #selector(ignoreNextAction),
            keyEquivalent: ""
        )
        ignoreItem.target = self
        menu.addItem(ignoreItem)

        let queueTitle = controller.queueActive
            ? "Stop Queue Mode (\(controller.queueEntries.count) left)"
            : "Start Queue Mode"
        let queueItem = NSMenuItem(title: queueTitle, action: #selector(toggleQueueAction), keyEquivalent: "")
        queueItem.target = self
        menu.addItem(queueItem)

        menu.addItem(.separator())

        // Recent 5 submenu for mouse users (PRD Section 4L)
        let recentMenu = NSMenu()
        if controller.recentFive.isEmpty {
            let empty = NSMenuItem(title: "No recent items", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            recentMenu.addItem(empty)
        } else {
            for (idx, item) in controller.recentFive.enumerated() {
                let label = ContentUtils.makePreview(from: item.customTitle ?? item.preview, maxLength: 48)
                let entry = NSMenuItem(title: label, action: #selector(selectRecentItem(_:)), keyEquivalent: "")
                entry.target = self
                entry.tag = idx
                recentMenu.addItem(entry)
            }
        }
        let recentRoot = NSMenuItem(title: "Recent 5", action: nil, keyEquivalent: "")
        recentRoot.submenu = recentMenu
        menu.addItem(recentRoot)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettingsAction), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let fixItItem = NSMenuItem(title: "Not Working? (Fix-it)", action: #selector(openFixItAction), keyEquivalent: "")
        fixItItem.target = self
        menu.addItem(fixItItem)

        let updateItem = NSMenuItem(title: "Check for Updates…", action: #selector(checkUpdatesAction), keyEquivalent: "")
        updateItem.target = self
        menu.addItem(updateItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit ClipDock", action: #selector(quitAction), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func openPanelAction() { onLeftClick() }
    @objc private func togglePauseAction() { controller.togglePause() }
    @objc private func ignoreNextAction() { controller.triggerIgnoreNextCopy() }
    @objc private func toggleQueueAction() { controller.toggleQueueMode() }
    @objc private func openSettingsAction() { onOpenSettings() }
    @objc private func openFixItAction() { onOpenFixIt() }
    @objc private func checkUpdatesAction() { onCheckUpdates() }
    @objc private func quitAction() { NSApplication.shared.terminate(nil) }

    @objc private func selectRecentItem(_ sender: NSMenuItem) {
        let idx = sender.tag
        guard controller.recentFive.indices.contains(idx) else { return }
        controller.paste(controller.recentFive[idx], mode: .standard)
    }

    /// Template icon `doc.on.clipboard`, compositing a small indicator dot when paused (PRD Section 9.2).
    private static func makeStatusIcon(isPaused: Bool) -> NSImage? {
        guard let base = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "ClipDock") else {
            return nil
        }
        guard isPaused else {
            base.isTemplate = true
            return base
        }

        let size = NSSize(width: 18, height: 18)
        let composed = NSImage(size: size, flipped: false) { rect in
            base.draw(in: NSRect(x: 1, y: 1, width: 15, height: 16))
            NSColor.black.setFill()
            NSBezierPath(ovalIn: NSRect(x: rect.width - 5.5, y: 1.5, width: 4.5, height: 4.5)).fill()
            return true
        }
        composed.isTemplate = true
        return composed
    }
}
