import ClipDockCore
import SwiftUI

public struct SnippetsTabView: View {
    @ObservedObject var controller: ClipDockController
    @State private var showNewSheet = false
    @State private var editingSnippet: Snippet?

    public var body: some View {
        VStack(spacing: Theme.Spacing.xs) {
            if filteredSnippets.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(filteredSnippets) { snippet in
                            snippetRow(snippet)
                        }
                    }
                    .padding(.horizontal, Theme.Spacing.sm)
                }
            }

            HStack {
                Button {
                    editingSnippet = nil
                    showNewSheet = true
                } label: {
                    Label("New Snippet", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                Spacer()
            }
            .padding(.horizontal, Theme.Spacing.sm)
            .padding(.bottom, Theme.Spacing.xs)
        }
        .sheet(isPresented: $showNewSheet) {
            SnippetEditorSheet(
                snippet: editingSnippet,
                isPowerMode: controller.settings.mode == .power,
                pinboards: controller.pinboards,
                onSave: { snippet in
                    controller.saveSnippet(snippet)
                    showNewSheet = false
                },
                onCancel: { showNewSheet = false }
            )
        }
    }

    private var filteredSnippets: [Snippet] {
        let q = controller.searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return controller.snippets }
        return controller.snippets.filter {
            $0.title.lowercased().contains(q)
                || $0.body.lowercased().contains(q)
                || ($0.abbreviation?.lowercased().contains(q) ?? false)
        }
    }

    private func snippetRow(_ snippet: Snippet) -> some View {
        HStack(spacing: Theme.Spacing.xs) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(snippet.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    if controller.settings.mode == .power, let abbr = snippet.abbreviation, !abbr.isEmpty {
                        Text(abbr)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Theme.accentSoft, in: Capsule())
                    }
                }
                Text(ContentUtils.makePreview(from: snippet.body, maxLength: 90))
                    .font(Theme.Typography.metadata)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }
            Spacer()
            Button {
                editingSnippet = snippet
                showNewSheet = true
            } label: {
                Image(systemName: "pencil")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Edit snippet \(snippet.title)")

            Button {
                controller.deleteSnippet(id: snippet.id)
            } label: {
                Image(systemName: "trash")
                    .foregroundStyle(Theme.danger)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete snippet \(snippet.title)")
        }
        .padding(.horizontal, Theme.Spacing.sm)
        .padding(.vertical, 8)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.button))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.button).stroke(Theme.border, lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture {
            controller.pasteSnippet(snippet)
        }
    }

    private var emptyState: some View {
        VStack(spacing: Theme.Spacing.xs) {
            Image(systemName: "text.badge.star")
                .font(.system(size: 28))
                .foregroundStyle(Theme.textTertiary)
            Text("No snippets yet")
                .font(Theme.Typography.title)
                .foregroundStyle(Theme.textPrimary)
            Text("Save reusable replies, addresses, or commands here.")
                .font(Theme.Typography.metadata)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
            Button("Create First Snippet") {
                editingSnippet = nil
                showNewSheet = true
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Theme.Spacing.lg)
    }
}

public struct SnippetEditorSheet: View {
    let existing: Snippet?
    let isPowerMode: Bool
    let pinboards: [Pinboard]
    let onSave: (Snippet) -> Void
    let onCancel: () -> Void

    @State private var title: String
    @State private var bodyText: String
    @State private var abbreviation: String
    @State private var pinboardID: UUID?

    public init(
        snippet: Snippet?,
        isPowerMode: Bool,
        pinboards: [Pinboard],
        onSave: @escaping (Snippet) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.existing = snippet
        self.isPowerMode = isPowerMode
        self.pinboards = pinboards
        self.onSave = onSave
        self.onCancel = onCancel
        _title = State(initialValue: snippet?.title ?? "")
        _bodyText = State(initialValue: snippet?.body ?? "")
        _abbreviation = State(initialValue: snippet?.abbreviation ?? "")
        _pinboardID = State(initialValue: snippet?.pinboardID)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text(existing == nil ? "New Snippet" : "Edit Snippet")
                .font(Theme.Typography.title)

            TextField("Title (e.g. Email Signature)", text: $title)
                .textFieldStyle(.roundedBorder)

            if isPowerMode {
                TextField("Optional abbreviation (e.g. ;sig)", text: $abbreviation)
                    .textFieldStyle(.roundedBorder)
            }

            TextEditor(text: $bodyText)
                .font(Theme.Typography.rowText)
                .frame(minHeight: 120)
                .padding(4)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.button))
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.button).stroke(Theme.border, lineWidth: 1))

            HStack {
                Spacer()
                Button("Cancel", action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button("Save") {
                    let trimmedAbbr = abbreviation.trimmingCharacters(in: .whitespacesAndNewlines)
                    let saved = Snippet(
                        id: existing?.id ?? UUID(),
                        title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                        body: bodyText,
                        abbreviation: trimmedAbbr.isEmpty ? nil : trimmedAbbr,
                        pinboardID: pinboardID
                    )
                    onSave(saved)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || bodyText.isEmpty)
            }
        }
        .padding(Theme.Spacing.md)
        .frame(width: 360, height: 280)
    }
}

public struct QueueTabView: View {
    @ObservedObject var controller: ClipDockController
    @State private var splitInput: String = ""
    @State private var delimiter: QueueSplitDelimiter = .newline
    @State private var showSplitSheet: Bool = false

    public var body: some View {
        VStack(spacing: Theme.Spacing.xs) {
            HStack {
                Toggle(isOn: Binding(
                    get: { controller.queueActive },
                    set: { _ in controller.toggleQueueMode() }
                )) {
                    Label(
                        controller.queueActive ? "Queue Mode Active (\(controller.queueEntries.count) left)" : "Queue Mode Off",
                        systemImage: "list.number"
                    )
                    .foregroundStyle(controller.queueActive ? Theme.queue : Theme.textPrimary)
                }
                .toggleStyle(.switch)

                Spacer()

                Button("Split Text…") { showSplitSheet = true }
                    .buttonStyle(.bordered)
            }
            .padding(.horizontal, Theme.Spacing.sm)
            .padding(.top, 4)

            if controller.queueEntries.isEmpty {
                VStack(spacing: Theme.Spacing.xs) {
                    Image(systemName: "list.number")
                        .font(.system(size: 28))
                        .foregroundStyle(Theme.queue)
                    Text("Queue is empty")
                        .font(Theme.Typography.title)
                    Text("Turn on Queue Mode and copy several items, or split lines/commas into a paste sequence. Press ⇧⌘B or click Next to paste in order.")
                        .font(Theme.Typography.metadata)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                    Button("Split Text into Queue") { showSplitSheet = true }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.queue)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(Theme.Spacing.lg)
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(Array(controller.queueEntries.enumerated()), id: \.element.id) { idx, entry in
                            HStack {
                                Text("\(idx + 1)")
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(idx == 0 ? Theme.onAccent : Theme.textSecondary)
                                    .frame(width: 22, height: 22)
                                    .background(idx == 0 ? Theme.queue : Theme.border.opacity(0.6), in: Circle())
                                Text(entry.preview)
                                    .font(Theme.Typography.rowText)
                                    .lineLimit(1)
                                Spacer()
                                Button {
                                    controller.removeFromQueue(id: entry.id)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 11))
                                        .foregroundStyle(Theme.textTertiary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, Theme.Spacing.sm)
                            .padding(.vertical, 6)
                            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.button))
                        }
                    }
                    .padding(.horizontal, Theme.Spacing.sm)
                }

                HStack {
                    Button("Clear Queue", role: .destructive) { controller.clearQueue() }
                    Spacer()
                    Button {
                        controller.pasteNextInQueue()
                    } label: {
                        Label("Paste Next (⇧⌘B)", systemImage: "arrow.right.circle.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.queue)
                }
                .padding(.horizontal, Theme.Spacing.sm)
                .padding(.bottom, Theme.Spacing.xs)
            }
        }
        .sheet(isPresented: $showSplitSheet) {
            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                Text("Split Text into Queue")
                    .font(Theme.Typography.title)
                Picker("Split by", selection: $delimiter) {
                    ForEach(QueueSplitDelimiter.allCases, id: \.self) { d in
                        Text(d.label).tag(d)
                    }
                }
                .pickerStyle(.segmented)

                TextEditor(text: $splitInput)
                    .font(Theme.Typography.rowText)
                    .frame(minHeight: 120)
                    .padding(4)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.button))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.button).stroke(Theme.border, lineWidth: 1))

                HStack {
                    Spacer()
                    Button("Cancel") { showSplitSheet = false }
                    Button("Add to Queue") {
                        controller.splitIntoQueue(splitInput, delimiter: delimiter)
                        splitInput = ""
                        showSplitSheet = false
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.queue)
                    .disabled(splitInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(Theme.Spacing.md)
            .frame(width: 360, height: 280)
        }
    }
}
