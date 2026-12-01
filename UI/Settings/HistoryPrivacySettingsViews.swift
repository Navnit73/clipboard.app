import AppKit
import ClipDockCore
import SwiftUI

public struct HistorySettingsTab: View {
    @ObservedObject var controller: ClipDockController
    @State private var confirmClearAll = false

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                GroupBox("History Limits") {
                    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                        HStack {
                            VStack(alignment: .leading) {
                                Text("Maximum unpinned items")
                                Text("Pinned items are always kept. Free default is 200 (adjustable).")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            Spacer()
                            Stepper(
                                "\(controller.settings.maxItems)",
                                value: Binding(
                                    get: { controller.settings.maxItems },
                                    set: { val in controller.updateSettings { $0.maxItems = val } }
                                ),
                                in: 20...10_000,
                                step: 50
                            )
                        }

                        Divider()

                        HStack {
                            VStack(alignment: .leading) {
                                Text("Keep history for (days)")
                                Text("Older unpinned clips are removed automatically at launch and daily.")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            Spacer()
                            Stepper(
                                "\(controller.settings.retentionDays) days",
                                value: Binding(
                                    get: { controller.settings.retentionDays },
                                    set: { val in controller.updateSettings { $0.retentionDays = val } }
                                ),
                                in: 1...365
                            )
                        }

                        Divider()

                        HStack {
                            VStack(alignment: .leading) {
                                Text("Maximum image size")
                                Text("Larger images are skipped to keep disk and memory light.")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            Spacer()
                            Stepper(
                                "\(controller.settings.maxImageSizeMB) MB",
                                value: Binding(
                                    get: { controller.settings.maxImageSizeMB },
                                    set: { val in controller.updateSettings { $0.maxImageSizeMB = val } }
                                ),
                                in: 1...100
                            )
                        }
                    }
                    .padding(Theme.Spacing.xs)
                }

                GroupBox("Storage Manager") {
                    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                        if let stats = controller.storageStats {
                            HStack {
                                Label(
                                    ByteCountFormatter.string(fromByteCount: stats.totalBytes, countStyle: .file),
                                    systemImage: "internaldrive"
                                )
                                .font(Theme.Typography.title)
                                Spacer()
                                Text("\(stats.totalItems) total • \(stats.pinnedItems) pinned")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }

                            if !stats.byType.isEmpty {
                                Text("Delete unpinned by type")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                                ForEach(stats.byType) { stat in
                                    HStack {
                                        TypeTagBadge(type: stat.type)
                                        Text("\(stat.itemCount) items")
                                            .font(Theme.Typography.metadata)
                                        Spacer()
                                        Button("Remove Unpinned") { controller.deleteByType(stat.type) }
                                            .buttonStyle(.bordered)
                                    }
                                }
                            }

                            if !stats.byApp.isEmpty {
                                Divider()
                                Text("Delete unpinned by source app")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                                ForEach(stats.byApp.prefix(6)) { app in
                                    HStack {
                                        Text(app.appName)
                                            .font(Theme.Typography.rowText)
                                        Text("(\(app.itemCount))")
                                            .font(Theme.Typography.metadata)
                                            .foregroundStyle(Theme.textSecondary)
                                        Spacer()
                                        Button("Remove Unpinned") { controller.deleteByApp(app.bundleID) }
                                            .buttonStyle(.bordered)
                                    }
                                }
                            }
                        }

                        Divider()

                        HStack(spacing: Theme.Spacing.xs) {
                            Button("Delete Older Than 7 Days") { controller.deleteOlderThan(days: 7) }
                            Button("Clear Unpinned") { controller.clearUnpinned() }
                            Spacer()
                            Button("Clear Everything…", role: .destructive) { confirmClearAll = true }
                        }

                        Divider()

                        HStack {
                            VStack(alignment: .leading) {
                                Text("Storage Folder")
                                Text(controller.settings.customStoragePath ?? controller.store.baseDirectory.path)
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer()
                            Button("Choose Folder…") { chooseCustomFolder() }
                        }
                    }
                    .padding(Theme.Spacing.xs)
                }
            }
            .padding(Theme.Spacing.md)
        }
        .alert("Clear all clipboard history?", isPresented: $confirmClearAll) {
            Button("Cancel", role: .cancel) {}
            Button("Clear All", role: .destructive) { controller.clearAll() }
        } message: {
            Text("This deletes all saved clips, including pinned items and image attachments. Snippets and pinboards remain.")
        }
    }

    private func chooseCustomFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Use Folder"
        if panel.runModal() == .OK, let url = panel.url {
            controller.updateSettings { $0.customStoragePath = url.path }
        }
    }
}

public struct PrivacySettingsTab: View {
    @ObservedObject var controller: ClipDockController
    @State private var newBundleID: String = ""
    @State private var newPasteboardType: String = ""
    @State private var showPrivacySheet = false

    private let expiryOptions: [(String, Int)] = [
        ("10 minutes", 10),
        ("30 minutes", 30),
        ("1 hour", 60),
        ("24 hours", 1440),
        ("7 days", 10_080),
    ]

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                HStack {
                    Label("Your clips stay strictly on this Mac.", systemImage: "lock.shield.fill")
                        .foregroundStyle(Theme.success)
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Button("Is my data private?") { showPrivacySheet = true }
                        .buttonStyle(.bordered)
                }
                .padding(Theme.Spacing.sm)
                .background(Theme.success.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.Radius.button))

                GroupBox("Protection Controls") {
                    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                        Picker("Auto-expire detected sensitive items", selection: Binding(
                            get: { controller.settings.sensitiveExpiryMinutes },
                            set: { val in controller.updateSettings { $0.sensitiveExpiryMinutes = val } }
                        )) {
                            ForEach(expiryOptions, id: \.1) { label, mins in
                                Text(label).tag(mins)
                            }
                        }
                        Text("Cards (Luhn), API keys, private keys, and IDs are masked in the list and deleted automatically.")
                            .font(Theme.Typography.metadata)
                            .foregroundStyle(Theme.textSecondary)

                        Divider()

                        Toggle(isOn: Binding(
                            get: { controller.settings.ignoreUniversalClipboard },
                            set: { val in controller.updateSettings { $0.ignoreUniversalClipboard = val } }
                        )) {
                            VStack(alignment: .leading) {
                                Text("Ignore Apple Universal Clipboard")
                                Text("Skips items copied on your iPhone or iPad (`com.apple.is-remote-clipboard`).")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }

                        Toggle(isOn: Binding(
                            get: { controller.settings.windowAwarePause },
                            set: { val in controller.updateSettings { $0.windowAwarePause = val } }
                        )) {
                            VStack(alignment: .leading) {
                                Text("Pause on login & password windows")
                                Text("Best-effort check that skips copies when the active window title looks like a sign-in page.")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }

                        Toggle(isOn: Binding(
                            get: { controller.settings.touchIDLock },
                            set: { val in controller.updateSettings { $0.touchIDLock = val } }
                        )) {
                            VStack(alignment: .leading) {
                                Text("Require Touch ID before opening panel")
                                Text("Locks your clipboard history behind Touch ID or your Mac password.")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }

                        Toggle(isOn: Binding(
                            get: { controller.settings.hideOnScreenShare },
                            set: { val in controller.updateSettings { $0.hideOnScreenShare = val } }
                        )) {
                            VStack(alignment: .leading) {
                                Text("Hide panel during screen sharing & recording")
                                Text("Prevents the ClipDock panel from appearing in Zoom, Meet, OBS, or screenshots.")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }

                        Toggle(isOn: Binding(
                            get: { controller.settings.clearOnQuit },
                            set: { val in controller.updateSettings { $0.clearOnQuit = val } }
                        )) {
                            VStack(alignment: .leading) {
                                Text("Clear clipboard history on Quit")
                                Text("Wipes saved items whenever you quit ClipDock or log out.")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }
                    }
                    .padding(Theme.Spacing.xs)
                }

                GroupBox("Ignored Apps") {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text("Copies from these apps are never saved. Common password managers are ignored by default.")
                            .font(Theme.Typography.metadata)
                            .foregroundStyle(Theme.textSecondary)

                        ForEach(controller.settings.ignoredApps, id: \.self) { app in
                            HStack {
                                Text(app)
                                    .font(Theme.Typography.code)
                                Spacer()
                                Button {
                                    controller.updateSettings { $0.ignoredApps.removeAll { $0 == app } }
                                } label: {
                                    Image(systemName: "minus.circle")
                                        .foregroundStyle(Theme.danger)
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        HStack {
                            TextField("Bundle ID (e.g. com.example.app)", text: $newBundleID)
                                .textFieldStyle(.roundedBorder)
                            Button("Add") {
                                let clean = newBundleID.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !clean.isEmpty else { return }
                                controller.updateSettings {
                                    if !$0.ignoredApps.contains(clean) { $0.ignoredApps.append(clean) }
                                }
                                newBundleID = ""
                            }
                            Button("Pick App…") { pickIgnoredApp() }
                        }
                    }
                    .padding(Theme.Spacing.xs)
                }

                if controller.settings.mode == .power {
                    GroupBox("Ignored Pasteboard Types (Power Mode)") {
                        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                            Text("Always ignored: TransientType, ConcealedType, AutoGeneratedType, and common password manager markers.")
                                .font(Theme.Typography.metadata)
                                .foregroundStyle(Theme.textSecondary)
                            ForEach(controller.settings.ignoredPasteboardTypes, id: \.self) { type in
                                HStack {
                                    Text(type).font(Theme.Typography.code)
                                    Spacer()
                                    Button {
                                        controller.updateSettings { $0.ignoredPasteboardTypes.removeAll { $0 == type } }
                                    } label: {
                                        Image(systemName: "minus.circle").foregroundStyle(Theme.danger)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            HStack {
                                TextField("Custom UTI (e.g. com.app.secret)", text: $newPasteboardType)
                                    .textFieldStyle(.roundedBorder)
                                Button("Add") {
                                    let clean = newPasteboardType.trimmingCharacters(in: .whitespacesAndNewlines)
                                    guard !clean.isEmpty else { return }
                                    controller.updateSettings {
                                        if !$0.ignoredPasteboardTypes.contains(clean) { $0.ignoredPasteboardTypes.append(clean) }
                                    }
                                    newPasteboardType = ""
                                }
                            }
                        }
                        .padding(Theme.Spacing.xs)
                    }
                }
            }
            .padding(Theme.Spacing.md)
        }
        .sheet(isPresented: $showPrivacySheet) {
            PrivacyPromiseSheet(onClose: { showPrivacySheet = false })
        }
    }

    private func pickIgnoredApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        if panel.runModal() == .OK,
           let url = panel.url,
           let bundleID = Bundle(url: url)?.bundleIdentifier {
            controller.updateSettings {
                if !$0.ignoredApps.contains(bundleID) { $0.ignoredApps.append(bundleID) }
            }
        }
    }
}

public struct PrivacyPromiseSheet: View {
    let onClose: () -> Void

    public var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Label("Is my data private?", systemImage: "lock.shield.fill")
                .font(Theme.Typography.title)
                .foregroundStyle(Theme.success)

            Text("Yes. ClipDock is built local-first:")
                .font(.system(size: 13, weight: .semibold))

            bullet("All clipboard text and images are stored only on this Mac.")
            bullet("No accounts, no cloud sync in v1, no analytics, and no tracking.")
            bullet("Zero network calls (optional update checks are disabled unless enabled).")
            bullet("Password managers and concealed/transient pasteboard types are always ignored.")
            bullet("Detected cards, API keys, and private keys are masked and auto-expire.")
            bullet("Diagnostic reports never include your clipboard items.")

            Spacer()
            HStack {
                Spacer()
                Button("Done", action: onClose)
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
            }
        }
        .padding(Theme.Spacing.md)
        .frame(width: 400, height: 300)
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Theme.success)
                .font(.system(size: 12))
            Text(text)
                .font(Theme.Typography.rowText)
                .foregroundStyle(Theme.textPrimary)
        }
    }
}
