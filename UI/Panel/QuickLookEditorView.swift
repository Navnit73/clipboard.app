import AppKit
import ClipDockCore
import SwiftUI

/// Space-bar Quick Look preview with rich code/JSON/color/OCR views, smart actions, and inline editing.
public struct QuickLookEditorView: View {
    @ObservedObject var controller: ClipDockController
    let item: ClipItem

    @State private var draftText: String
    @State private var draftTitle: String
    @State private var revealSensitive: Bool = false
    @State private var isEditingCode: Bool = false

    public init(controller: ClipDockController, item: ClipItem) {
        self.controller = controller
        self.item = item
        _draftText = State(initialValue: item.contentText ?? "")
        _draftTitle = State(initialValue: item.customTitle ?? "")
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(spacing: 8) {
                TypeTagBadge(type: item.type)
                if item.isSensitive {
                    Label("Sensitive", systemImage: "lock.shield.fill")
                        .font(Theme.Typography.metadata)
                        .foregroundStyle(Theme.sensitive)
                }
                if let anchor = item.sourceContext {
                    Label(anchor, systemImage: "chevron.left.forwardslash.chevron.right")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                if item.type == .code && !item.isSensitive {
                    Button(isEditingCode ? "Preview" : "Edit") { isEditingCode.toggle() }
                        .buttonStyle(.bordered)
                }
                Button("Close") { controller.previewItem = nil }
                    .keyboardShortcut(.cancelAction)
            }

            TextField("Optional custom title…", text: $draftTitle)
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel("Custom title")

            previewContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            smartQuickStrip

            HStack(spacing: Theme.Spacing.xs) {
                if !controller.pinboards.isEmpty {
                    Menu {
                        Button("No Pinboard") { controller.moveItem(item, toPinboard: nil) }
                        Divider()
                        ForEach(controller.pinboards) { board in
                            Button(board.name) { controller.moveItem(item, toPinboard: board.id) }
                        }
                    } label: {
                        Label("Pinboard", systemImage: "folder")
                    }
                }

                Button {
                    controller.pasteAsFile(item)
                    controller.previewItem = nil
                } label: {
                    Label("As File", systemImage: "doc.badge.arrow.up")
                }

                Button {
                    controller.enqueue(item)
                    controller.previewItem = nil
                } label: {
                    Label("Queue", systemImage: "list.number")
                }

                Spacer()

                if item.type != .image && (!item.isSensitive || revealSensitive) {
                    Button("Save") {
                        controller.saveEditedItem(item, newText: draftText, newTitle: draftTitle)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                }

                Button(controller.settings.autoPaste ? "Paste" : "Copy") {
                    controller.paste(item, mode: .standard)
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(Theme.Spacing.md)
        .frame(width: 480, height: 420)
        .background(Theme.background)
    }

    @ViewBuilder
    private var smartQuickStrip: some View {
        let entities = (!item.isSensitive && item.contentText != nil)
            ? SmartEntities.detect(in: item.contentText!)
            : DetectedEntities(emails: [], phones: [])
        let actions = item.isSensitive ? [] : SmartActions.availableActions(for: item)

        if !entities.isEmpty || !actions.isEmpty || item.type == .link {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    if item.type == .link,
                       let raw = item.contentText,
                       let url = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)) {
                        Button {
                            NSWorkspace.shared.open(url)
                        } label: {
                            Label("Open Link", systemImage: "safari")
                                .font(Theme.Typography.metadata)
                        }
                        .buttonStyle(.bordered)
                    }

                    ForEach(entities.emails.prefix(2), id: \.self) { email in
                        Button {
                            if let url = URL(string: "mailto:\(email)") { NSWorkspace.shared.open(url) }
                        } label: {
                            Label(email, systemImage: "envelope")
                                .font(Theme.Typography.metadata)
                        }
                        .buttonStyle(.bordered)
                    }

                    ForEach(entities.phones.prefix(2), id: \.self) { phone in
                        Button {
                            let digits = phone.filter { $0.isNumber || $0 == "+" }
                            if let url = URL(string: "tel:\(digits)") { NSWorkspace.shared.open(url) }
                        } label: {
                            Label(phone, systemImage: "phone")
                                .font(Theme.Typography.metadata)
                        }
                        .buttonStyle(.bordered)
                    }

                    if !actions.isEmpty {
                        Menu {
                            ForEach(actions) { action in
                                Button {
                                    controller.applySmartAction(action, to: item)
                                    controller.previewItem = nil
                                } label: {
                                    Label(action.title, systemImage: action.symbolName)
                                }
                            }
                        } label: {
                            Label("Smart Actions", systemImage: "wand.and.stars")
                                .font(Theme.Typography.metadata)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var previewContent: some View {
        if item.type == .image,
           let path = item.filePath,
           let url = controller.store.attachmentURL(for: path),
           let nsImage = NSImage(contentsOf: url) {
            VStack(spacing: Theme.Spacing.xs) {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.button))

                if let ocr = item.ocrText, !ocr.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Label("Extracted Text (OCR)", systemImage: "text.viewfinder")
                                .font(Theme.Typography.metadata)
                                .foregroundStyle(Theme.accent)
                            Spacer()
                            Button("Copy OCR Text") { controller.copyPlainText(ocr) }
                                .font(Theme.Typography.metadata)
                                .buttonStyle(.bordered)
                        }
                        ScrollView {
                            Text(ocr)
                                .font(Theme.Typography.metadata)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: 68)
                    }
                    .padding(6)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.button))
                } else {
                    HStack {
                        Text("No OCR text yet.")
                            .font(Theme.Typography.metadata)
                            .foregroundStyle(Theme.textTertiary)
                        Spacer()
                        Button("Extract Text (OCR)") { controller.runOCR(for: item) }
                            .font(Theme.Typography.metadata)
                            .buttonStyle(.bordered)
                    }
                }
            }
        } else if item.type == .color, let parsed = item.contentText.flatMap(ParsedColor.parse) {
            VStack(spacing: Theme.Spacing.sm) {
                RoundedRectangle(cornerRadius: Theme.Radius.card)
                    .fill(Color(.sRGB, red: parsed.red, green: parsed.green, blue: parsed.blue, opacity: parsed.alpha))
                    .frame(height: 110)
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card).stroke(Theme.border, lineWidth: 1))
                HStack(spacing: Theme.Spacing.md) {
                    Text("HEX: \(parsed.hexString)").font(Theme.Typography.code)
                    Text("RGB: \(Int((parsed.red * 255).rounded())), \(Int((parsed.green * 255).rounded())), \(Int((parsed.blue * 255).rounded()))")
                        .font(Theme.Typography.code)
                }
                TextField("Edit color…", text: $draftText)
                    .font(Theme.Typography.code)
                    .textFieldStyle(.roundedBorder)
            }
        } else if item.isSensitive && !revealSensitive {
            VStack(spacing: Theme.Spacing.sm) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(Theme.sensitive)
                Text("Sensitive content is masked for your privacy.")
                    .font(Theme.Typography.rowText)
                    .foregroundStyle(Theme.textPrimary)
                if let exp = item.expiresAt {
                    Text("Auto-expires \(exp, style: .relative)")
                        .font(Theme.Typography.metadata)
                        .foregroundStyle(Theme.textSecondary)
                }
                Button("Reveal Content") { revealSensitive = true }
                    .buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.button))
        } else if item.type == .code && !isEditingCode {
            let pretty = SmartActions.apply(.formatJSON, to: draftText) ?? draftText
            ScrollView {
                Text(SyntaxHighlighter.highlight(pretty))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
            }
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.button))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.button).stroke(Theme.border, lineWidth: 1))
        } else {
            TextEditor(text: $draftText)
                .font(item.type == .code ? Theme.Typography.code : Theme.Typography.rowText)
                .padding(6)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.button))
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.button).stroke(Theme.border, lineWidth: 1))
        }
    }
}

/// Command palette popover opened via ⌘K on the currently selected item.
public struct ActionPaletteView: View {
    @ObservedObject var controller: ClipDockController
    let item: ClipItem

    public var body: some View {
        let smartActions = item.isSensitive ? [] : SmartActions.availableActions(for: item)
        let entities = (!item.isSensitive && item.contentText != nil)
            ? SmartEntities.detect(in: item.contentText!)
            : DetectedEntities(emails: [], phones: [])

        VStack(alignment: .leading, spacing: 4) {
            Text("Actions")
                .font(Theme.Typography.metadata)
                .foregroundStyle(Theme.textSecondary)
                .padding(.horizontal, 8)
                .padding(.top, 4)

            actionRow(controller.settings.autoPaste ? "Paste" : "Copy", symbol: "doc.on.clipboard", shortcut: "↵") {
                controller.showActionMenu = false
                controller.paste(item, mode: .standard)
            }
            actionRow("Paste as Plain Text", symbol: "textformat", shortcut: "⌥↵") {
                controller.showActionMenu = false
                controller.paste(item, mode: .plainText)
            }
            actionRow("Paste + Enter (Terminal)", symbol: "return", shortcut: "⇧↵") {
                controller.showActionMenu = false
                controller.paste(item, mode: .pasteAndEnter)
            }
            actionRow(item.type == .image ? "Paste as PNG File" : "Paste as File", symbol: "doc.badge.arrow.up", shortcut: "") {
                controller.showActionMenu = false
                controller.pasteAsFile(item)
            }

            if !smartActions.isEmpty {
                Divider()
                Menu {
                    ForEach(smartActions) { action in
                        Button {
                            controller.showActionMenu = false
                            controller.applySmartAction(action, to: item)
                        } label: {
                            Label(action.title, systemImage: action.symbolName)
                        }
                    }
                } label: {
                    Label("Smart Actions…", systemImage: "wand.and.stars")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }

            if let email = entities.emails.first {
                actionRow("Email \(email)", symbol: "envelope", shortcut: "") {
                    controller.showActionMenu = false
                    if let url = URL(string: "mailto:\(email)") { NSWorkspace.shared.open(url) }
                }
            }
            if let phone = entities.phones.first {
                actionRow("Call \(phone)", symbol: "phone", shortcut: "") {
                    controller.showActionMenu = false
                    let digits = phone.filter { $0.isNumber || $0 == "+" }
                    if let url = URL(string: "tel:\(digits)") { NSWorkspace.shared.open(url) }
                }
            }

            Divider()
            actionRow(item.isPinned ? "Unpin" : "Pin", symbol: item.isPinned ? "pin.slash" : "pin", shortcut: "⌘P") {
                controller.showActionMenu = false
                controller.togglePin(item)
            }
            actionRow("Quick Look / Edit", symbol: "eye", shortcut: "Space") {
                controller.showActionMenu = false
                controller.previewItem = item
            }
            if item.type == .image && item.ocrText == nil {
                actionRow("Extract Text (OCR)", symbol: "text.viewfinder", shortcut: "") {
                    controller.showActionMenu = false
                    controller.runOCR(for: item)
                }
            }
            actionRow("Add to Queue", symbol: "list.number", shortcut: "") {
                controller.showActionMenu = false
                controller.enqueue(item)
            }
            if let text = item.contentText, text.contains("\n") {
                actionRow("Split Lines into Queue", symbol: "text.line.first.and.arrowtriangle.forward", shortcut: "") {
                    controller.showActionMenu = false
                    controller.splitIntoQueue(text, delimiter: .newline)
                }
            }
            if let text = item.contentText, text.contains(",") {
                actionRow("Split Commas into Queue", symbol: "ellipsis", shortcut: "") {
                    controller.showActionMenu = false
                    controller.splitIntoQueue(text, delimiter: .comma)
                }
            }
            if !controller.pinboards.isEmpty {
                Divider()
                Menu {
                    Button("None") {
                        controller.showActionMenu = false
                        controller.moveItem(item, toPinboard: nil)
                    }
                    ForEach(controller.pinboards) { board in
                        Button(board.name) {
                            controller.showActionMenu = false
                            controller.moveItem(item, toPinboard: board.id)
                        }
                    }
                } label: {
                    Label("Move to Pinboard…", systemImage: "folder")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }
            Divider()
            actionRow("Delete", symbol: "trash", shortcut: "⌫", isDestructive: true) {
                controller.showActionMenu = false
                controller.deleteItem(item)
            }
        }
        .padding(Theme.Spacing.xs)
        .frame(width: 250)
    }

    private func actionRow(
        _ title: String,
        symbol: String,
        shortcut: String,
        isDestructive: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                Label(title, systemImage: symbol)
                    .foregroundStyle(isDestructive ? Theme.danger : Theme.textPrimary)
                Spacer()
                if !shortcut.isEmpty {
                    Text(shortcut)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Theme.textTertiary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
