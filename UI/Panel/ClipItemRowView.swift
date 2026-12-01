import AppKit
import ClipDockCore
import SwiftUI

public struct TypeTagBadge: View {
    let type: ClipItemType

    public init(type: ClipItemType) {
        self.type = type
    }

    public var body: some View {
        let style = Theme.tag(for: type)
        HStack(spacing: 3) {
            Image(systemName: style.symbolName)
                .font(.system(size: 10, weight: .semibold))
            Text(style.label)
                .font(.system(size: 10, weight: .medium))
        }
        .foregroundStyle(style.color)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(style.color.opacity(0.12), in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Type \(style.label)")
    }
}

@MainActor
enum AppIconCache {
    // Double optional: a cached `nil` remembers apps that are no longer installed.
    private static var cache: [String: NSImage?] = [:]

    static func icon(for bundleID: String?) -> NSImage? {
        guard let bundleID else { return nil }
        if let hit = cache[bundleID] { return hit }
        var img: NSImage?
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            img = NSWorkspace.shared.icon(forFile: url.path)
            img?.size = NSSize(width: 32, height: 32)
        }
        cache[bundleID] = .some(img)
        return img
    }
}

/// Decodes a downscaled thumbnail once per file so redraws (hover, scroll) never re-read full-size images from disk.
@MainActor
enum ThumbnailCache {
    private static let cache: NSCache<NSURL, NSImage> = {
        let c = NSCache<NSURL, NSImage>()
        c.countLimit = 300
        return c
    }()

    static func image(at url: URL) -> NSImage? {
        if let hit = cache.object(forKey: url as NSURL) { return hit }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 360,
        ]
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
        else { return nil }
        let img = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        cache.setObject(img, forKey: url as NSURL)
        return img
    }
}

public enum ClipFormat {
    /// Compact age ("now", "5m", "3h", "Yesterday", "4d") instead of the verbose relative style.
    public static func shortAge(_ date: Date, now: Date = Date()) -> String {
        let s = Int(now.timeIntervalSince(date))
        if s < 60 { return "now" }
        if s < 3600 { return "\(s / 60)m" }
        if s < 86_400 { return "\(s / 3600)h" }
        if s < 172_800 { return "Yesterday" }
        return "\(s / 86_400)d"
    }

    /// Files are stored as newline-joined paths; show the file name (plus a count) instead of the full path.
    public static func title(for item: ClipItem) -> String {
        if let custom = item.customTitle, !custom.isEmpty { return custom }
        guard item.type == .file, let text = item.contentText else { return item.preview }
        let paths = text.components(separatedBy: .newlines).filter { !$0.isEmpty }
        guard let first = paths.first else { return item.preview }
        let name = (first as NSString).lastPathComponent
        return paths.count > 1 ? "\(name) +\(paths.count - 1) more" : name
    }
}

public struct ClipRowView: View {
    let item: ClipItem
    let index: Int
    let isSelected: Bool
    let compact: Bool
    let pinboard: Pinboard?
    let attachmentURL: URL?
    let favicon: NSImage?
    let calcResult: String?
    let onCopyCalc: ((String) -> Void)?
    let onPin: (() -> Void)?
    let onDelete: (() -> Void)?
    @State private var hovering = false

    public init(
        item: ClipItem,
        index: Int,
        isSelected: Bool,
        compact: Bool,
        pinboard: Pinboard?,
        attachmentURL: URL?,
        favicon: NSImage? = nil,
        calcResult: String? = nil,
        onCopyCalc: ((String) -> Void)? = nil,
        onPin: (() -> Void)? = nil,
        onDelete: (() -> Void)? = nil
    ) {
        self.item = item
        self.index = index
        self.isSelected = isSelected
        self.compact = compact
        self.pinboard = pinboard
        self.attachmentURL = attachmentURL
        self.favicon = favicon
        self.calcResult = calcResult
        self.onCopyCalc = onCopyCalc
        self.onPin = onPin
        self.onDelete = onDelete
    }

    public var body: some View {
        HStack(spacing: 10) {
            leadingTile

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(ClipFormat.title(for: item))
                        .font(item.type == .code ? Theme.Typography.code : .system(size: 13, weight: .medium))
                        .foregroundStyle(item.isSensitive ? Theme.sensitive : Theme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    if let calcResult {
                        Button {
                            onCopyCalc?(calcResult)
                        } label: {
                            Text("= \(calcResult)")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(Theme.success)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(Theme.success.opacity(0.14), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .help("Click to copy calculated result")
                    }
                }

                if !compact {
                    HStack(spacing: 6) {
                        TypeTagBadge(type: item.type)
                        if item.isSensitive {
                            Label("Sensitive", systemImage: "lock.shield")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Theme.sensitive)
                        }
                        if item.ocrText != nil {
                            Label("OCR", systemImage: "text.viewfinder")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Theme.accent)
                        }
                        if let pinboard {
                            HStack(spacing: 3) {
                                Circle()
                                    .fill(Color(hexString: pinboard.colorHex) ?? Theme.accent)
                                    .frame(width: 6, height: 6)
                                Text(pinboard.name)
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }
                        Text(item.sourceContext ?? item.sourceAppName ?? "")
                            .font(Theme.Typography.metadata)
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }
                }
            }

            Spacer(minLength: 4)

            trailing
        }
        .padding(.horizontal, 10)
        .frame(minHeight: compact ? Theme.Layout.compactRowHeight : 52)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isSelected ? Theme.accent.opacity(0.18) : (hovering ? Color.primary.opacity(0.05) : Color.clear))
        )
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
        .accessibilityAction(named: item.isPinned ? "Unpin" : "Pin") { onPin?() }
        .accessibilityAction(named: "Delete") { onDelete?() }
    }

    @ViewBuilder
    private var trailing: some View {
        if hovering || isSelected, onPin != nil || onDelete != nil {
            HStack(spacing: 2) {
                if let onPin {
                    rowButton(item.isPinned ? "pin.slash" : "pin", help: item.isPinned ? "Unpin" : "Pin", action: onPin)
                }
                // Delete shows only under the pointer so a stray click on the selected row can't remove a clip.
                if let onDelete, hovering {
                    rowButton("trash", help: "Delete", action: onDelete)
                }
            }
        } else {
            HStack(spacing: 6) {
                if item.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.pin)
                        .accessibilityLabel("Pinned")
                }
                VStack(alignment: .trailing, spacing: 3) {
                    Text(ClipFormat.shortAge(item.lastUsedAt))
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.textSecondary)
                    if index < 9 {
                        Text("⌘\(index + 1)")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
        }
    }

    private func rowButton(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 24, height: 24)
                .background(Color.primary.opacity(0.08), in: Circle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }

    private var thumbnail: NSImage? { attachmentURL.flatMap(ThumbnailCache.image(at:)) }

    /// 34pt rounded tile: image thumbnail, colour swatch, or the source app's icon with a type glyph fallback.
    @ViewBuilder
    private var leadingTile: some View {
        let size: CGFloat = compact ? 24 : 34
        Group {
            switch item.type {
            case .color:
                let parsed = item.contentText.flatMap(ParsedColor.parse)
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(parsed.map { Color(.sRGB, red: $0.red, green: $0.green, blue: $0.blue, opacity: $0.alpha) } ?? Theme.accent)
            case .image where thumbnail != nil:
                if let img = thumbnail {
                    Image(nsImage: img).resizable().scaledToFill()
                }
            case .link where favicon != nil:
                if let favicon {
                    Image(nsImage: favicon).resizable().scaledToFit().padding(7)
                        .background(Color.primary.opacity(0.06))
                }
            default:
                if let icon = AppIconCache.icon(for: item.sourceAppBundleID), !item.isSensitive {
                    Image(nsImage: icon).resizable().scaledToFit().padding(2)
                } else {
                    let style = Theme.tag(for: item.type)
                    Image(systemName: item.isSensitive ? "lock.shield.fill" : style.symbolName)
                        .font(.system(size: compact ? 11 : 14, weight: .medium))
                        .foregroundStyle(item.isSensitive ? Theme.sensitive : style.color)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background((item.isSensitive ? Theme.sensitive : style.color).opacity(0.14))
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var accessibilitySummary: String {
        let base = item.isSensitive ? "Sensitive item, masked" : ClipFormat.title(for: item)
        let pinText = item.isPinned ? ", pinned" : ""
        let appText = item.sourceAppName.map { ", from \($0)" } ?? ""
        return "\(Theme.tag(for: item.type).label): \(base)\(appText)\(pinText)"
    }
}

public struct ClipCardView: View {
    let item: ClipItem
    let index: Int
    let isSelected: Bool
    let pinboard: Pinboard?
    let attachmentURL: URL?
    let favicon: NSImage?
    let calcResult: String?

    public init(
        item: ClipItem,
        index: Int,
        isSelected: Bool,
        pinboard: Pinboard?,
        attachmentURL: URL?,
        favicon: NSImage? = nil,
        calcResult: String? = nil
    ) {
        self.item = item
        self.index = index
        self.isSelected = isSelected
        self.pinboard = pinboard
        self.attachmentURL = attachmentURL
        self.favicon = favicon
        self.calcResult = calcResult
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack {
                TypeTagBadge(type: item.type)
                Spacer()
                if item.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.pin)
                }
                if index < 9 {
                    Text("⌘\(index + 1)")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Theme.textSecondary)
                }
            }

            cardBody
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            if let calcResult {
                Text("= \(calcResult)")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.success)
            }

            HStack(spacing: 4) {
                if let favicon {
                    Image(nsImage: favicon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 12, height: 12)
                } else if let pinboard {
                    Circle()
                        .fill(Color(hexString: pinboard.colorHex) ?? Theme.accent)
                        .frame(width: 6, height: 6)
                }
                Text(item.sourceContext ?? item.sourceAppName ?? "Clipboard")
                    .font(Theme.Typography.metadata)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                Spacer()
                Text(ClipFormat.shortAge(item.lastUsedAt))
                    .font(Theme.Typography.metadata)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(Theme.Spacing.sm)
        .frame(width: Theme.Layout.cardWidth, height: 156)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card)
                .fill(isSelected ? Theme.accent.opacity(0.18) : Color.primary.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.card)
                .stroke(isSelected ? Theme.accent : Color.primary.opacity(0.08), lineWidth: isSelected ? 1.5 : 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(Theme.tag(for: item.type).label): \(item.isSensitive ? "Sensitive item" : item.preview)")
    }

    @ViewBuilder
    private var cardBody: some View {
        switch item.type {
        case .image:
            if let attachmentURL, let nsImage = ThumbnailCache.image(at: attachmentURL) {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 86)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                Text(item.preview)
                    .font(Theme.Typography.rowText)
                    .foregroundStyle(Theme.textSecondary)
            }
        case .color:
            let parsed = item.contentText.flatMap(ParsedColor.parse)
            let swatch = parsed.map { Color(.sRGB, red: $0.red, green: $0.green, blue: $0.blue, opacity: $0.alpha) } ?? Theme.accent
            VStack(alignment: .leading, spacing: 6) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(swatch)
                    .frame(height: 54)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.border, lineWidth: 1))
                Text(item.preview)
                    .font(Theme.Typography.code)
                    .foregroundStyle(Theme.textPrimary)
            }
        default:
            Text(ClipFormat.title(for: item))
                .font(item.type == .code ? Theme.Typography.code : Theme.Typography.rowText)
                .foregroundStyle(item.isSensitive ? Theme.sensitive : Theme.textPrimary)
                .lineLimit(4)
        }
    }
}
