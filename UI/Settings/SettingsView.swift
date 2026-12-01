import ClipDockCore
import SwiftUI

public struct SettingsView: View {
    @ObservedObject var controller: ClipDockController
    @State private var accessibilityGranted = AccessibilityPermission.isGranted()
    @State private var showPrivacySheet = false

    public init(controller: ClipDockController) {
        self.controller = controller
    }

    public var body: some View {
        TabView {
            generalTab
                .tabItem { Label("General", systemImage: "gearshape") }
            pastingTab
                .tabItem { Label("Pasting", systemImage: "doc.on.clipboard") }
            SmartSettingsTab(controller: controller)
                .tabItem { Label("Smart", systemImage: "wand.and.stars") }
            HistorySettingsTab(controller: controller)
                .tabItem { Label("History", systemImage: "clock") }
            PrivacySettingsTab(controller: controller)
                .tabItem { Label("Privacy", systemImage: "lock.shield") }
            SnippetsPinboardsSettingsTab(controller: controller)
                .tabItem { Label("Snippets", systemImage: "text.badge.star") }
            BackupSettingsTab(controller: controller)
                .tabItem { Label("Backup", systemImage: "externaldrive") }
            aboutTab
                .tabItem { Label("About", systemImage: "info.circle") }
        }
        .frame(width: 620, height: 500)
        .sheet(isPresented: $showPrivacySheet) {
            PrivacyPromiseSheet(onClose: { showPrivacySheet = false })
        }
    }

    private var generalTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                GroupBox("Experience Mode") {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Picker("Mode", selection: Binding(
                            get: { controller.settings.mode },
                            set: { val in controller.updateSettings { $0.mode = val } }
                        )) {
                            Text("Simple Mode").tag(AppMode.simple)
                            Text("Power Mode").tag(AppMode.power)
                        }
                        .pickerStyle(.segmented)

                        Text(controller.settings.mode == .simple
                             ? "Simple Mode shows only search, history, paste, pin, snippets, and core settings."
                             : "Power Mode reveals Queue tab, snippet abbreviations, custom pasteboard type exclusions, and faster polling.")
                            .font(Theme.Typography.metadata)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .padding(Theme.Spacing.xs)
                }

                GroupBox("Shortcuts") {
                    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading) {
                                Text("Open ClipDock panel")
                                Text("Press this shortcut from any app to search your clipboard.")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            Spacer()
                            HotkeyRecorderView(combo: Binding(
                                get: { controller.settings.panelHotkey },
                                set: { val in controller.updateSettings { $0.panelHotkey = val } }
                            ))
                        }

                        Divider()

                        HStack {
                            VStack(alignment: .leading) {
                                Text("Settings shortcut (always active)")
                                Text("Cannot be removed so you can never lock yourself out if the menu bar icon is hidden.")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            Spacer()
                            Text(HotkeyCombo.lockedSettings.displayString)
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .foregroundStyle(Theme.textSecondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Theme.border.opacity(0.4), in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                    .padding(Theme.Spacing.xs)
                }

                GroupBox("Appearance & Panel") {
                    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                        Picker("Appearance", selection: Binding(
                            get: { controller.settings.appearance },
                            set: { val in controller.updateSettings { $0.appearance = val } }
                        )) {
                            Text("System").tag(AppAppearance.system)
                            Text("Light").tag(AppAppearance.light)
                            Text("Dark").tag(AppAppearance.dark)
                        }
                        .pickerStyle(.segmented)

                        Picker("Panel layout", selection: Binding(
                            get: { controller.settings.panelLayout },
                            set: { val in controller.updateSettings { $0.panelLayout = val } }
                        )) {
                            Text("Centered List").tag(PanelLayout.centeredList)
                            Text("Bottom Card Strip").tag(PanelLayout.bottomCards)
                        }
                        .pickerStyle(.segmented)

                        if controller.settings.panelLayout == .centeredList {
                            Picker("Open position", selection: Binding(
                                get: { controller.settings.panelPosition },
                                set: { val in controller.updateSettings { $0.panelPosition = val } }
                            )) {
                                Text("Near cursor").tag(PanelPosition.cursor)
                                Text("Screen center").tag(PanelPosition.center)
                            }
                            .pickerStyle(.segmented)
                        }

                        Toggle("Compact list rows (32 pt)", isOn: Binding(
                            get: { controller.settings.compactRows },
                            set: { val in controller.updateSettings { $0.compactRows = val } }
                        ))

                        Toggle("Open without animation", isOn: Binding(
                            get: { controller.settings.openWithoutAnimation },
                            set: { val in controller.updateSettings { $0.openWithoutAnimation = val } }
                        ))

                        Toggle("Play subtle sound on copy/paste", isOn: Binding(
                            get: { controller.settings.playSounds },
                            set: { val in controller.updateSettings { $0.playSounds = val } }
                        ))

                        Toggle("Launch ClipDock at login", isOn: Binding(
                            get: { controller.settings.launchAtLogin },
                            set: { val in controller.updateSettings { $0.launchAtLogin = val } }
                        ))

                        Toggle(isOn: Binding(
                            get: { controller.settings.hideMenuBarIcon },
                            set: { val in controller.updateSettings { $0.hideMenuBarIcon = val } }
                        )) {
                            VStack(alignment: .leading) {
                                Text("Hide menu bar icon")
                                Text("Reopen ClipDock from Applications or press ⌥⌘, anytime to open Settings.")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }

                        if controller.settings.mode == .power {
                            Divider()
                            Stepper(
                                "Clipboard poll speed: \(controller.settings.pollingIntervalMs) ms",
                                value: Binding(
                                    get: { controller.settings.pollingIntervalMs },
                                    set: { val in controller.updateSettings { $0.pollingIntervalMs = val } }
                                ),
                                in: 100...1000,
                                step: 100
                            )
                        }
                    }
                    .padding(Theme.Spacing.xs)
                }
            }
            .padding(Theme.Spacing.md)
        }
    }

    private var pastingTab: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            GroupBox("Pasting Behavior") {
                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    Toggle(isOn: Binding(
                        get: { controller.settings.autoPaste },
                        set: { val in
                            controller.updateSettings { $0.autoPaste = val }
                            accessibilityGranted = AccessibilityPermission.isGranted()
                        }
                    )) {
                        VStack(alignment: .leading) {
                            Text("Auto-paste into the active app")
                            Text("Off by default (copy-only needs no permission). Turning this on pastes immediately after you press Enter.")
                                .font(Theme.Typography.metadata)
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }

                    HStack(spacing: Theme.Spacing.xs) {
                        Image(systemName: accessibilityGranted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(accessibilityGranted ? Theme.success : Theme.warning)
                        Text(accessibilityGranted
                             ? "Accessibility permission is granted."
                             : "Accessibility permission is needed only for Auto-paste.")
                            .font(Theme.Typography.metadata)
                        Spacer()
                        Button("Check Again") { accessibilityGranted = AccessibilityPermission.isGranted() }
                        if !accessibilityGranted {
                            Button("Grant Permission…") {
                                _ = AccessibilityPermission.requestPrompt()
                                AccessibilityPermission.openSystemSettings()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Theme.accent)
                        }
                    }
                    .padding(Theme.Spacing.xs)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.button))

                    Divider()

                    Toggle(isOn: Binding(
                        get: { controller.settings.plainTextDefault },
                        set: { val in controller.updateSettings { $0.plainTextDefault = val } }
                    )) {
                        VStack(alignment: .leading) {
                            Text("Paste as plain text by default")
                            Text("Strips fonts, colors, and formatting. You can always press ⌥Enter for a one-off plain-text paste.")
                                .font(Theme.Typography.metadata)
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
                .padding(Theme.Spacing.xs)
            }
            Spacer()
        }
        .padding(Theme.Spacing.md)
        .onAppear { accessibilityGranted = AccessibilityPermission.isGranted() }
    }

    private var aboutTab: some View {
        VStack(spacing: Theme.Spacing.md) {
            Image(systemName: "doc.on.clipboard.fill")
                .font(.system(size: 44))
                .foregroundStyle(Theme.accent)
            Text("ClipDock")
                .font(.system(size: 20, weight: .bold))
            Text("The clipboard manager anyone can use in 60 seconds, with power features that stay out of the way until you want them.")
                .font(Theme.Typography.rowText)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 400)

            HStack(spacing: Theme.Spacing.sm) {
                Button("Open Fix-it Diagnostics") { controller.onOpenFixIt?() }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                Button("Re-run Onboarding") { controller.onOpenOnboarding?() }
                Button("Is my data private?") { showPrivacySheet = true }
            }

            Text("Version 1.1.0 • Local-only storage • Zero analytics")
                .font(Theme.Typography.metadata)
                .foregroundStyle(Theme.textTertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Theme.Spacing.lg)
    }
}
