import AppKit
import ClipDockCore
import SwiftUI
import UniformTypeIdentifiers

public struct SnippetsPinboardsSettingsTab: View {
    @ObservedObject var controller: ClipDockController
    @State private var newBoardName: String = ""
    @State private var selectedColorHex: String = Theme.pinboardHexColors[0]
    @State private var showNewSnippet = false
    @State private var editingSnippet: Snippet?

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                GroupBox("Pinboards (Named Collections)") {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text("Group pinned items into color-coded collections like \"Email replies\" or \"Addresses\".")
                            .font(Theme.Typography.metadata)
                            .foregroundStyle(Theme.textSecondary)

                        ForEach(controller.pinboards) { board in
                            HStack {
                                Circle()
                                    .fill(Color(hexString: board.colorHex) ?? Theme.accent)
                                    .frame(width: 10, height: 10)
                                Text(board.name)
                                    .font(Theme.Typography.rowText)
                                Spacer()
                                Button {
                                    controller.deletePinboard(id: board.id)
                                } label: {
                                    Image(systemName: "trash").foregroundStyle(Theme.danger)
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        HStack(spacing: Theme.Spacing.xs) {
                            TextField("New pinboard name…", text: $newBoardName)
                                .textFieldStyle(.roundedBorder)
                            HStack(spacing: 4) {
                                ForEach(Theme.pinboardHexColors, id: \.self) { hex in
                                    Circle()
                                        .fill(Color(hexString: hex) ?? Theme.accent)
                                        .frame(width: 14, height: 14)
                                        .overlay(
                                            Circle().stroke(Theme.textPrimary, lineWidth: selectedColorHex == hex ? 2 : 0)
                                        )
                                        .onTapGesture { selectedColorHex = hex }
                                }
                            }
                            Button("Add") {
                                let clean = newBoardName.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !clean.isEmpty else { return }
                                let board = Pinboard(name: clean, colorHex: selectedColorHex, sortOrder: controller.pinboards.count)
                                controller.savePinboard(board)
                                newBoardName = ""
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Theme.accent)
                        }
                    }
                    .padding(Theme.Spacing.xs)
                }

                GroupBox("Snippets") {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        HStack {
                            Text("Reusable templates stored separately from rolling clipboard history.")
                                .font(Theme.Typography.metadata)
                                .foregroundStyle(Theme.textSecondary)
                            Spacer()
                            Button("Add Snippet") {
                                editingSnippet = nil
                                showNewSnippet = true
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Theme.accent)
                        }

                        ForEach(controller.snippets) { snippet in
                            HStack {
                                VStack(alignment: .leading) {
                                    HStack {
                                        Text(snippet.title).font(.system(size: 13, weight: .semibold))
                                        if controller.settings.mode == .power, let abbr = snippet.abbreviation {
                                            Text(abbr)
                                                .font(Theme.Typography.code)
                                                .foregroundStyle(Theme.accent)
                                        }
                                    }
                                    Text(ContentUtils.makePreview(from: snippet.body, maxLength: 80))
                                        .font(Theme.Typography.metadata)
                                        .foregroundStyle(Theme.textSecondary)
                                }
                                Spacer()
                                Button("Edit") {
                                    editingSnippet = snippet
                                    showNewSnippet = true
                                }
                                Button(role: .destructive) {
                                    controller.deleteSnippet(id: snippet.id)
                                } label: {
                                    Image(systemName: "trash")
                                }
                            }
                        }
                    }
                    .padding(Theme.Spacing.xs)
                }
            }
            .padding(Theme.Spacing.md)
        }
        .sheet(isPresented: $showNewSnippet) {
            SnippetEditorSheet(
                snippet: editingSnippet,
                isPowerMode: controller.settings.mode == .power,
                pinboards: controller.pinboards,
                onSave: { snippet in
                    controller.saveSnippet(snippet)
                    showNewSnippet = false
                },
                onCancel: { showNewSnippet = false }
            )
        }
    }
}

public struct BackupSettingsTab: View {
    @ObservedObject var controller: ClipDockController
    @State private var includeSensitive = false
    @State private var confirmSensitiveExport = false
    @State private var pendingFormat: ExportFormat?
    @State private var feedback: String?

    private enum ExportFormat { case json, csv, text }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                GroupBox("Export Clipboard History") {
                    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                        Text("Save a local backup of your history, pinboards, and snippets. Sensitive items are excluded by default.")
                            .font(Theme.Typography.metadata)
                            .foregroundStyle(Theme.textSecondary)

                        Toggle("Include sensitive items in export", isOn: $includeSensitive)

                        HStack(spacing: Theme.Spacing.xs) {
                            Button("Export JSON…") { triggerExport(.json) }
                                .buttonStyle(.borderedProminent)
                                .tint(Theme.accent)
                            Button("Export CSV…") { triggerExport(.csv) }
                            Button("Export Plain Text…") { triggerExport(.text) }
                        }
                    }
                    .padding(Theme.Spacing.xs)
                }

                GroupBox("Import & Migrate") {
                    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                        Text("Import from a ClipDock JSON backup, Maccy (`Storage.sqlite` or JSON), or Flycut (`.plist`). Original files are opened read-only and never modified.")
                            .font(Theme.Typography.metadata)
                            .foregroundStyle(Theme.textSecondary)

                        HStack(spacing: Theme.Spacing.xs) {
                            Button("Import ClipDock JSON…") { importClipDock() }
                            Button("Import from Maccy…") { importMaccy() }
                            Button("Import from Flycut…") { importFlycut() }
                        }
                    }
                    .padding(Theme.Spacing.xs)
                }

                if let feedback {
                    Text(feedback)
                        .font(Theme.Typography.rowText)
                        .foregroundStyle(Theme.accent)
                        .padding(Theme.Spacing.xs)
                }
            }
            .padding(Theme.Spacing.md)
        }
        .alert("Include sensitive items?", isPresented: $confirmSensitiveExport) {
            Button("Cancel", role: .cancel) { pendingFormat = nil }
            Button("Export Including Sensitive", role: .destructive) {
                if let fmt = pendingFormat { runExport(fmt, includeSensitive: true) }
                pendingFormat = nil
            }
        } message: {
            Text("Sensitive items (such as API keys or card numbers) will be written in plain text to your exported file.")
        }
    }

    private func triggerExport(_ format: ExportFormat) {
        if includeSensitive {
            pendingFormat = format
            confirmSensitiveExport = true
        } else {
            runExport(format, includeSensitive: false)
        }
    }

    private func runExport(_ format: ExportFormat, includeSensitive: Bool) {
        let panel = NSSavePanel()
        switch format {
        case .json:
            panel.nameFieldStringValue = "ClipDock-Backup.json"
            panel.allowedContentTypes = [.json]
        case .csv:
            panel.nameFieldStringValue = "ClipDock-History.csv"
            panel.allowedContentTypes = [.commaSeparatedText]
        case .text:
            panel.nameFieldStringValue = "ClipDock-History.txt"
            panel.allowedContentTypes = [.plainText]
        }

        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            switch format {
            case .json:
                let data = try ExportImportService.exportJSON(from: controller.store, includeSensitive: includeSensitive)
                try data.write(to: url, options: .atomic)
            case .csv:
                let csv = try ExportImportService.exportCSV(from: controller.store, includeSensitive: includeSensitive)
                try csv.write(to: url, atomically: true, encoding: .utf8)
            case .text:
                let txt = try ExportImportService.exportPlainText(from: controller.store, includeSensitive: includeSensitive)
                try txt.write(to: url, atomically: true, encoding: .utf8)
            }
            feedback = "Saved export to \(url.lastPathComponent)."
        } catch {
            feedback = "Export could not be saved: \(error.localizedDescription)"
        }
    }

    private func importClipDock() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try Data(contentsOf: url)
            let report = try ExportImportService.importClipDockJSON(data, into: controller.store)
            controller.reloadAll()
            feedback = "Imported \(report.importedItems) items, \(report.importedPinboards) pinboards, and \(report.importedSnippets) snippets."
        } catch {
            feedback = error.localizedDescription
        }
    }

    private func importMaccy() {
        let panel = NSOpenPanel()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let count = try ExportImportService.importMaccy(from: url, into: controller.store)
            controller.reloadAll()
            feedback = "Imported \(count) items from Maccy."
        } catch {
            feedback = error.localizedDescription
        }
    }

    private func importFlycut() {
        let panel = NSOpenPanel()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let count = try ExportImportService.importFlycut(from: url, into: controller.store)
            controller.reloadAll()
            feedback = "Imported \(count) items from Flycut."
        } catch {
            feedback = error.localizedDescription
        }
    }
}
