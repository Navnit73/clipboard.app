import AppKit
import ClipDockCore
import SwiftUI

/// Non-activating floating NSPanel that preserves previous app focus and supports screen-share hiding.
@MainActor
public final class FloatingPanel: NSPanel {
    public var onDismiss: (() -> Void)?

    public init<Content: View>(rootView: Content) {
        super.init(
            contentRect: NSRect(
                x: 0, y: 0,
                width: Theme.Layout.listPanelWidth,
                height: Theme.Layout.listPanelHeight
            ),
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        animationBehavior = .none

        let hosting = NSHostingView(rootView: rootView)
        hosting.wantsLayer = true
        hosting.layer?.cornerRadius = Theme.Radius.panel
        hosting.layer?.masksToBounds = true
        contentView = hosting
    }

    public override var canBecomeKey: Bool { true }
    public override var canBecomeMain: Bool { false }

    public override func resignKey() {
        super.resignKey()
        // Keep panel open when a Quick Look sheet or Action Palette popover takes key focus.
        guard attachedSheet == nil, (childWindows?.isEmpty ?? true) else { return }
        onDismiss?()
    }

    public override func cancelOperation(_ sender: Any?) {
        onDismiss?()
    }

    public func applyPrivacyAndAppearance(settings: AppSettings) {
        // Prevent panel from appearing in Zoom/Meet/OBS/QuickTime when hideOnScreenShare is on.
        sharingType = settings.hideOnScreenShare ? .none : .readOnly
        switch settings.appearance {
        case .system: appearance = nil
        case .light: appearance = NSAppearance(named: .aqua)
        case .dark: appearance = NSAppearance(named: .darkAqua)
        }
    }

    public func present(settings: AppSettings) {
        applyPrivacyAndAppearance(settings: settings)
        let frame = targetFrame(for: settings)
        setFrame(frame, display: true)

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let duration = Theme.motionDuration(
            reduceMotion: reduceMotion,
            openWithoutAnimation: settings.openWithoutAnimation
        )

        if duration > 0 {
            alphaValue = 0
            orderFrontRegardless()
            makeKey()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = duration
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                animator().alphaValue = 1
            }
        } else {
            alphaValue = 1
            orderFrontRegardless()
            makeKey()
        }
    }

    public func dismiss(settings: AppSettings, immediate: Bool = false) {
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let duration = immediate ? 0 : Theme.motionDuration(
            reduceMotion: reduceMotion,
            openWithoutAnimation: settings.openWithoutAnimation
        )

        if duration > 0 && isVisible {
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = duration
                animator().alphaValue = 0
            }, completionHandler: { [weak self] in
                Task { @MainActor in
                    self?.orderOut(nil)
                    self?.alphaValue = 1
                }
            })
        } else {
            orderOut(nil)
            alphaValue = 1
        }
    }

    private func targetFrame(for settings: AppSettings) -> NSRect {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)

        switch settings.panelLayout {
        case .bottomCards:
            let width = min(visible.width - 32, 1360)
            let height: CGFloat = 280
            let x = visible.midX - width / 2
            let y = visible.minY + 16
            return NSRect(x: x, y: y, width: width, height: height)

        case .centeredList:
            let width = Theme.Layout.listPanelWidth
            let height = Theme.Layout.listPanelHeight
            if settings.panelPosition == .cursor {
                let rawX = mouse.x - width / 2
                let rawY = mouse.y - height + 36
                let clampedX = max(visible.minX + 12, min(rawX, visible.maxX - width - 12))
                let clampedY = max(visible.minY + 12, min(rawY, visible.maxY - height - 12))
                return NSRect(x: clampedX, y: clampedY, width: width, height: height)
            } else {
                return NSRect(
                    x: visible.midX - width / 2,
                    y: visible.midY - height / 2,
                    width: width,
                    height: height
                )
            }
        }
    }
}
