import AppKit
import ClipDockCore
import SwiftUI

public struct QuickPanelView: View {
    @ObservedObject var controller: ClipDockController
    @FocusState private var searchFocused: Bool
    @State private var keyMonitor: Any?

    public init(controller: ClipDockController) {
        self.controller = controller
    }

    public var body: some View {
        VStack(spacing: 0) {
            headerBar
            tabBar

            if controller.isPaused {
                pausedBanner
            }

            if let msg = controller.statusMessage {
                statusToast(msg)
            }

            switch controller.activeTab {
            case .history:
                filterBar
                historyBody
            case .snippets:
                SnippetsTabView(controller: controller)
            case .queue:
                QueueTabView(controller: controller)
            }

            Divider().opacity(0.4)
            footerHintsBar
        }
        // Blur for depth plus a mostly opaque surface tint so text keeps AA contrast over any wallpaper in Light mode.
        .background(VisualEffectBackground().overlay(Theme.surface.opacity(0.86)))
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .continuous)
                .stroke(Color.primary.opacity(0.10), lineWidth: 1)
        )
        .sheet(item: $controller.previewItem) { item in
            QuickLookEditorView(controller: controller, item: item)
        }
        .onAppear {
            searchFocused = true
            installKeyMonitor()
        }
        .onChange(of: controller.panelOpenCount) { _, _ in
            searchFocused = true
        }
        .onDisappear {
            removeKeyMonitor()
        }
    }

    private var headerBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Theme.textSecondary)
                .font(.system(size: 16, weight: .medium))

            TextField("Search clipboard history", text: $controller.searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 17))
                .foregroundStyle(Theme.textPrimary)
                .focused($searchFocused)
                .accessibilityLabel("Search clipboard history")

            if !controller.searchText.isEmpty {
                Button {
                    controller.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }

            Button {
                controller.onOpenSettings?()
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 26, height: 26)
                    .background(Color.primary.opacity(0.06), in: Circle())
            }
            .buttonStyle(.plain)
            .help("Settings (⌘,)")
            .accessibilityLabel("Open Settings")
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }

    /// Pill tabs live on their own row so labels never clip; app/date filters sit at the trailing edge.
    private var tabBar: some View {
        HStack(spacing: 6) {
            ForEach(visibleTabs) { tab in
                let active = controller.activeTab == tab
                let badge = tab == .queue ? controller.queueEntries.count : 0
                Button {
                    controller.activeTab = tab
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: tab.symbolName).font(.system(size: 11))
                        Text(tab.label).font(.system(size: 12, weight: .semibold))
                        if badge > 0 {
                            Text("\(badge)")
                                .font(.system(size: 10, weight: .bold))
                                .padding(.horizontal, 5)
                                .background(Theme.queue.opacity(0.25), in: Capsule())
                        }
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(active ? Theme.accent : Color.clear, in: Capsule())
                    .foregroundStyle(active ? Theme.onAccent : Theme.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.label)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
            Spacer(minLength: 0)
            if controller.activeTab == .history {
                filterMenu
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    private var filterMenu: some View {
        let active = controller.selectedSourceApp != nil || controller.selectedDateRange != .any
        return Menu {
            Menu("App") {
                Button("All Apps") { controller.selectedSourceApp = nil }
                ForEach(controller.sourceApps) { app in
                    Button("\(app.appName) (\(app.itemCount))") { controller.selectedSourceApp = app.bundleID }
                }
            }
            Menu("Date") {
                ForEach(DateFilterRange.allCases) { range in
                    Button(range.label) { controller.selectedDateRange = range }
                }
            }
            if active {
                Divider()
                Button("Reset Filters") {
                    controller.selectedSourceApp = nil
                    controller.selectedDateRange = .any
                }
            }
        } label: {
            Image(systemName: active ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                .font(.system(size: 15))
                .foregroundStyle(active ? Theme.accent : Theme.textSecondary)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Filter by app or date")
        .accessibilityLabel("Filters")
    }

    private var visibleTabs: [PanelTab] {
        // Simple Mode stays clean; Queue tab appears when Queue is active or in Power Mode.
        if controller.settings.mode == .power || controller.queueActive || !controller.queueEntries.isEmpty {
            return [.history, .snippets, .queue]
        }
        return [.history, .snippets]
    }

    private var pausedBanner: some View {
        HStack {
            Label("Capture is paused", systemImage: "pause.circle.fill")
                .font(Theme.Typography.metadata)
                .foregroundStyle(Theme.warning)
            Spacer()
            Button("Resume") { controller.togglePause() }
                .font(Theme.Typography.metadata)
                .buttonStyle(.bordered)
        }
        .padding(.horizontal, Theme.Spacing.sm)
        .padding(.vertical, 6)
        .background(Theme.warning.opacity(0.12))
    }

    private func statusToast(_ message: String) -> some View {
        HStack {
            Text(message)
                .font(Theme.Typography.metadata)
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            Button {
                controller.statusMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, Theme.Spacing.sm)
        .padding(.vertical, 5)
        .background(Theme.accentSoft)
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(FilterChip.allCases) { chip in
                    let active = controller.selectedChip == chip && controller.selectedPinboardID == nil
                    Button {
                        controller.selectedPinboardID = nil
                        controller.selectedChip = chip
                    } label: {
                        chipLabel(active: active, tint: Theme.accent) {
                            Image(systemName: chip.symbolName).font(.system(size: 10))
                            Text(chip.label)
                        }
                    }
                    .buttonStyle(.plain)
                }

                ForEach(controller.pinboards) { board in
                    let active = controller.selectedPinboardID == board.id
                    let tint = Color(hexString: board.colorHex) ?? Theme.accent
                    Button {
                        controller.selectedPinboardID = active ? nil : board.id
                    } label: {
                        chipLabel(active: active, tint: tint) {
                            Circle().fill(tint).frame(width: 7, height: 7)
                            Text(board.name)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
        }
        // Soft fade on the trailing edge hints that more chips scroll into view.
        .mask(
            HStack(spacing: 0) {
                Rectangle()
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 24)
            }
        )
    }

    private func chipLabel<C: View>(active: Bool, tint: Color, @ViewBuilder content: () -> C) -> some View {
        HStack(spacing: 4) { content() }
            .font(.system(size: 11, weight: .medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(active ? tint.opacity(0.22) : Color.primary.opacity(0.06), in: Capsule())
            .foregroundStyle(active ? tint : Theme.textSecondary)
            .overlay(Capsule().stroke(active ? tint.opacity(0.6) : Color.clear, lineWidth: 1))
    }

    @ViewBuilder
    private var historyBody: some View {
        if controller.items.isEmpty {
            emptyHistoryView
        } else if controller.settings.panelLayout == .bottomCards {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: true) {
                    LazyHStack(spacing: Theme.Spacing.sm) {
                        ForEach(Array(controller.items.enumerated()), id: \.element.id) { idx, item in
                            ClipCardView(
                                item: item,
                                index: idx,
                                isSelected: idx == controller.selectedIndex,
                                pinboard: pinboard(for: item),
                                attachmentURL: item.filePath.flatMap { controller.store.attachmentURL(for: $0) },
                                favicon: controller.faviconCache[item.id],
                                calcResult: calcResult(for: item)
                            )
                            .id(item.id)
                            .onTapGesture {
                                controller.selectedIndex = idx
                                controller.paste(item, mode: .standard)
                            }
                            .contextMenu { itemContextMenu(item) }
                        }
                    }
                    .padding(.horizontal, Theme.Spacing.sm)
                    .padding(.vertical, Theme.Spacing.xs)
                }
                .onChange(of: controller.selectedIndex) { _, _ in
                    if let id = controller.selectedItem?.id {
                        proxy.scrollTo(id, anchor: .center)
                    }
                }
            }
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(controller.items.enumerated()), id: \.element.id) { idx, item in
                            if let header = sectionHeader(at: idx) {
                                Text(header.uppercased())
                                    .font(.system(size: 10, weight: .semibold))
                                    .tracking(0.6)
                                    .foregroundStyle(Theme.textSecondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 10)
                                    .padding(.top, idx == 0 ? 2 : 10)
                                    .padding(.bottom, 2)
                                    .accessibilityAddTraits(.isHeader)
                            }
                            ClipRowView(
                                item: item,
                                index: idx,
                                isSelected: idx == controller.selectedIndex,
                                compact: controller.settings.compactRows,
                                pinboard: pinboard(for: item),
                                attachmentURL: item.filePath.flatMap { controller.store.attachmentURL(for: $0) },
                                favicon: controller.faviconCache[item.id],
                                calcResult: calcResult(for: item),
                                onCopyCalc: { result in controller.copyPlainText(result) },
                                onPin: { controller.togglePin(item) },
                                onDelete: { controller.deleteItem(item) }
                            )
                            .id(item.id)
                            .onTapGesture {
                                controller.selectedIndex = idx
                                controller.paste(item, mode: .standard)
                            }
                            .contextMenu { itemContextMenu(item) }
                            .popover(isPresented: Binding(
                                get: { controller.showActionMenu && idx == controller.selectedIndex },
                                set: { if !$0 { controller.showActionMenu = false } }
                            )) {
                                ActionPaletteView(controller: controller, item: item)
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                }
                .onChange(of: controller.selectedIndex) { _, _ in
                    if let id = controller.selectedItem?.id {
                        proxy.scrollTo(id)
                    }
                }
            }
        }
    }

    /// Group header shown when the bucket (Pinned / Today / Yesterday / This week / Earlier) changes; hidden while searching.
    private func sectionHeader(at idx: Int) -> String? {
        guard controller.searchText.isEmpty else { return nil }
        let bucket = bucketName(controller.items[idx])
        if idx == 0 { return bucket }
        return bucketName(controller.items[idx - 1]) == bucket ? nil : bucket
    }

    private func bucketName(_ item: ClipItem) -> String {
        if item.isPinned { return "Pinned" }
        let cal = Calendar.current
        if cal.isDateInToday(item.lastUsedAt) { return "Today" }
        if cal.isDateInYesterday(item.lastUsedAt) { return "Yesterday" }
        if let week = cal.date(byAdding: .day, value: -7, to: Date()), item.lastUsedAt > week { return "This week" }
        return "Earlier"
    }

    private var emptyHistoryView: some View {
        VStack(spacing: Theme.Spacing.xs) {
            Image(systemName: controller.hasActiveFilters ? "line.3.horizontal.decrease.circle" : "doc.on.clipboard")
                .font(.system(size: 30))
                .foregroundStyle(Theme.textSecondary)
            Text(controller.hasActiveFilters ? "No matching clips" : "Your clipboard history is empty")
                .font(Theme.Typography.title)
                .foregroundStyle(Theme.textPrimary)
            Text(controller.hasActiveFilters
                 ? "Try clearing your search or filters."
                 : "Copy anything with ⌘C and it will appear here automatically.")
                .font(Theme.Typography.metadata)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)

            if controller.hasActiveFilters {
                Button("Clear Filters") { controller.resetFilters() }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
            } else if controller.isPaused {
                Button("Resume Capture") { controller.togglePause() }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
            } else {
                Button("Open Settings") { controller.onOpenSettings?() }
                    .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Theme.Spacing.lg)
    }

    private var footerHintsBar: some View {
        HStack(spacing: 12) {
            hint("↵", controller.settings.autoPaste ? "Paste" : "Copy")
            hint("⌥↵", "Plain")
            hint("␣", "Preview")
            hint("⌘K", "Actions")
            Spacer()
            if controller.queueActive {
                Button {
                    controller.activeTab = .queue
                } label: {
                    Label("\(controller.queueEntries.count) queued", systemImage: "list.number")
                        .font(Theme.Typography.metadata)
                        .foregroundStyle(Theme.queue)
                }
                .buttonStyle(.plain)
            } else if controller.activeTab == .history {
                Text("\(controller.items.count) clips")
                    .font(Theme.Typography.metadata)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func hint(_ key: String, _ label: String) -> some View {
        HStack(spacing: 4) {
            Text(key)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.textSecondary)
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            Text(label)
                .font(.system(size: 10.5))
                .foregroundStyle(Theme.textSecondary)
        }
    }

    @ViewBuilder
    private func itemContextMenu(_ item: ClipItem) -> some View {
        Button(controller.settings.autoPaste ? "Paste" : "Copy") { controller.paste(item, mode: .standard) }
        Button("Paste as Plain Text") { controller.paste(item, mode: .plainText) }
        Button("Paste + Enter") { controller.paste(item, mode: .pasteAndEnter) }
        Button(item.type == .image ? "Paste as PNG File" : "Paste as File") { controller.pasteAsFile(item) }
        if !item.isSensitive {
            let smart = SmartActions.availableActions(for: item)
            if !smart.isEmpty {
                Menu("Smart Actions") {
                    ForEach(smart) { action in
                        Button(action.title) { controller.applySmartAction(action, to: item) }
                    }
                }
            }
        }
        Divider()
        Button(item.isPinned ? "Unpin" : "Pin") { controller.togglePin(item) }
        Button("Quick Look / Edit") { controller.previewItem = item }
        Button("Add to Queue") { controller.enqueue(item) }
        Divider()
        Button("Delete", role: .destructive) { controller.deleteItem(item) }
    }

    private func pinboard(for item: ClipItem) -> Pinboard? {
        guard let pid = item.pinboardID else { return nil }
        return controller.pinboards.first(where: { $0.id == pid })
    }

    private func calcResult(for item: ClipItem) -> String? {
        guard controller.settings.enableCalculator,
              !item.isSensitive,
              item.type == .text || item.type == .code,
              let text = item.contentText
        else { return nil }
        return InstantCalculator.evaluate(text)
    }

    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handleKeyEvent(event) ? nil : event
        }
    }

    private func removeKeyMonitor() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }

    private func handleKeyEvent(_ event: NSEvent) -> Bool {
        // Don't hijack keys when Quick Look sheet is open
        if controller.previewItem != nil { return false }

        let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        if event.keyCode == 53 { // Escape
            if controller.showActionMenu {
                controller.showActionMenu = false
            } else {
                controller.onClosePanel?(false)
            }
            return true
        }

        if mods == .command {
            if let chars = event.charactersIgnoringModifiers?.lowercased() {
                switch chars {
                case "1"..."9":
                    if let digit = Int(chars) {
                        controller.quickPaste(oneBasedIndex: digit)
                        return true
                    }
                case "p":
                    if let item = controller.selectedItem { controller.togglePin(item) }
                    return true
                case "k":
                    if controller.selectedItem != nil { controller.showActionMenu.toggle() }
                    return true
                case ",":
                    controller.onOpenSettings?()
                    return true
                default: break
                }
            }
            if event.keyCode == 51 { // ⌘⌫ delete
                if let item = controller.selectedItem { controller.deleteItem(item) }
                return true
            }
        }

        guard controller.activeTab == .history else { return false }

        switch event.keyCode {
        case 126: // Up arrow
            controller.moveSelection(by: -1)
            return true
        case 125: // Down arrow
            controller.moveSelection(by: 1)
            return true
        case 123 where controller.settings.panelLayout == .bottomCards: // Left
            controller.moveSelection(by: -1)
            return true
        case 124 where controller.settings.panelLayout == .bottomCards: // Right
            controller.moveSelection(by: 1)
            return true
        case 36: // Return
            if mods.contains(.option) {
                controller.pasteSelected(mode: .plainText)
            } else if mods.contains(.shift) {
                controller.pasteSelected(mode: .pasteAndEnter)
            } else {
                controller.pasteSelected(mode: .standard)
            }
            return true
        case 49 where controller.searchText.isEmpty && mods.isEmpty: // Space Quick Look
            if let item = controller.selectedItem {
                controller.previewItem = item
                return true
            }
        case 51 where controller.searchText.isEmpty && mods.isEmpty: // Backspace delete when search empty
            if let item = controller.selectedItem {
                controller.deleteItem(item)
                return true
            }
        default:
            break
        }
        return false
    }
}

/// Native frosted-glass backdrop; unlike SwiftUI materials it stays neutral instead of picking up the wallpaper's colour cast.
struct VisualEffectBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .popover
        v.blendingMode = .behindWindow
        v.state = .active
        return v
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
