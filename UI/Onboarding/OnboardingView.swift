import AppKit
import ClipDockCore
import SwiftUI

/// 4-screen skippable onboarding matching PRD Section 8.
public struct OnboardingView: View {
    @ObservedObject var controller: ClipDockController
    let onFinish: () -> Void

    @State private var step = 0
    @State private var accessibilityGranted = AccessibilityPermission.isGranted()
    @State private var tryItPassed = false
    @State private var tryMonitor: Any?
    @State private var pollTimer: Timer?

    public init(controller: ClipDockController, onFinish: @escaping () -> Void) {
        self.controller = controller
        self.onFinish = onFinish
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Progress bar
            HStack(spacing: 6) {
                ForEach(0..<4, id: \.self) { idx in
                    Capsule()
                        .fill(idx <= step ? Theme.accent : Theme.border)
                        .frame(height: 4)
                }
            }
            .padding(.horizontal, Theme.Spacing.lg)
            .padding(.top, Theme.Spacing.md)

            Group {
                switch step {
                case 0: welcomeScreen
                case 1: pastingScreen
                case 2: hotkeyScreen
                default: privacyScreen
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(Theme.Spacing.lg)

            Divider()

            HStack {
                Button("Skip") { completeOnboarding() }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.textSecondary)

                Spacer()

                if step > 0 {
                    Button("Back") { step -= 1 }
                }

                if step < 3 {
                    Button("Continue") { step += 1 }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                } else {
                    Button("Start ClipDock") { completeOnboarding() }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                }
            }
            .padding(Theme.Spacing.md)
        }
        .frame(width: 500, height: 420)
        .background(Theme.background)
        .onChange(of: step) { _, newStep in
            if newStep == 1 { startAccessibilityPoll() } else { stopAccessibilityPoll() }
            if newStep == 2 { startTryItMonitor() } else { stopTryItMonitor() }
        }
        .onDisappear {
            stopAccessibilityPoll()
            stopTryItMonitor()
        }
    }

    private var welcomeScreen: some View {
        VStack(spacing: Theme.Spacing.md) {
            Image(systemName: "doc.on.clipboard.fill")
                .font(.system(size: 52))
                .foregroundStyle(Theme.accent)
            Text("Copy once, paste anything.")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
            Text("ClipDock quietly remembers what you copy on this Mac so you can find and paste anything in one keystroke.")
                .font(Theme.Typography.rowText)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
        }
    }

    private var pastingScreen: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Text("Choose how pasting works")
                .font(.system(size: 18, weight: .semibold))

            choiceCard(
                title: "Copy only (Recommended)",
                subtitle: "Pressing Enter copies the item back to your clipboard so you paste with ⌘V. Requires zero macOS permissions.",
                selected: !controller.settings.autoPaste
            ) {
                controller.updateSettings { $0.autoPaste = false }
            }

            choiceCard(
                title: "Auto-paste directly into apps",
                subtitle: "Pressing Enter immediately pastes into the app you were using. Requires macOS Accessibility permission.",
                selected: controller.settings.autoPaste
            ) {
                controller.updateSettings { $0.autoPaste = true }
            }

            if controller.settings.autoPaste {
                HStack {
                    Image(systemName: accessibilityGranted ? "checkmark.circle.fill" : "exclamationmark.circle")
                        .foregroundStyle(accessibilityGranted ? Theme.success : Theme.warning)
                    Text(accessibilityGranted ? "Accessibility permission granted!" : "Waiting for Accessibility permission…")
                        .font(Theme.Typography.metadata)
                    Spacer()
                    if !accessibilityGranted {
                        Button("Open System Settings") {
                            _ = AccessibilityPermission.requestPrompt()
                            AccessibilityPermission.openSystemSettings()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                    }
                }
                .padding(Theme.Spacing.xs)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.button))
            }
        }
    }

    private var hotkeyScreen: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Text("Pick your shortcut")
                .font(.system(size: 18, weight: .semibold))
            Text("Press this shortcut anytime to pop open ClipDock.")
                .font(Theme.Typography.rowText)
                .foregroundStyle(Theme.textSecondary)

            HotkeyRecorderView(combo: Binding(
                get: { controller.settings.panelHotkey },
                set: { val in
                    tryItPassed = false
                    controller.updateSettings { $0.panelHotkey = val }
                }
            ))

            VStack(alignment: .leading, spacing: 6) {
                Text("Try it now")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                HStack {
                    Image(systemName: tryItPassed ? "checkmark.circle.fill" : "keyboard")
                        .foregroundStyle(tryItPassed ? Theme.success : Theme.accent)
                    Text(tryItPassed
                         ? "Nice! \(controller.settings.panelHotkey.displayString) works."
                         : "Press \(controller.settings.panelHotkey.displayString) right now to test it.")
                        .font(Theme.Typography.rowText)
                    Spacer()
                }
                .padding(Theme.Spacing.sm)
                .background(tryItPassed ? Theme.success.opacity(0.12) : Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.button))
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.button).stroke(tryItPassed ? Theme.success : Theme.border, lineWidth: 1))
            }
        }
    }

    private var privacyScreen: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Label("Private by default", systemImage: "lock.shield.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.success)

            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                privacyPoint("1Password, Bitwarden, Keychain Access, LastPass, Dashlane & KeePassXC are ignored automatically.")
                privacyPoint("Detected payment cards, API keys, and private keys are masked and auto-expire.")
                privacyPoint("Everything stays strictly on this Mac — zero accounts, zero analytics.")
            }

            Divider()

            Toggle(isOn: Binding(
                get: { controller.settings.touchIDLock },
                set: { val in controller.updateSettings { $0.touchIDLock = val } }
            )) {
                VStack(alignment: .leading) {
                    Text("Lock ClipDock with Touch ID (optional)")
                    Text("Ask for Touch ID before revealing your clipboard history.")
                        .font(Theme.Typography.metadata)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
    }

    private func privacyPoint(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Theme.success)
            Text(text).font(Theme.Typography.rowText)
        }
    }

    private func choiceCard(title: String, subtitle: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: Theme.Spacing.sm) {
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(selected ? Theme.accent : Theme.textTertiary)
                    .font(.system(size: 16))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(subtitle)
                        .font(Theme.Typography.metadata)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
            }
            .padding(Theme.Spacing.sm)
            .background(selected ? Theme.accentSoft : Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card).stroke(selected ? Theme.accent : Theme.border, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }

    private func startAccessibilityPoll() {
        stopAccessibilityPoll()
        accessibilityGranted = AccessibilityPermission.isGranted()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            Task { @MainActor in
                accessibilityGranted = AccessibilityPermission.isGranted()
            }
        }
    }

    private func stopAccessibilityPoll() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    private func startTryItMonitor() {
        stopTryItMonitor()
        tryMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let mods = HotkeyModifiers.from(eventFlags: event.modifierFlags.intersection(.deviceIndependentFlagsMask))
            let pressed = HotkeyCombo(keyCode: UInt32(event.keyCode), modifiers: mods)
            if pressed == controller.settings.panelHotkey {
                tryItPassed = true
                return nil
            }
            return event
        }
    }

    private func stopTryItMonitor() {
        if let tryMonitor {
            NSEvent.removeMonitor(tryMonitor)
            self.tryMonitor = nil
        }
    }

    private func completeOnboarding() {
        controller.updateSettings { $0.hasCompletedOnboarding = true }
        onFinish()
    }
}
