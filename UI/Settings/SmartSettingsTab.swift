import ClipDockCore
import SwiftUI

public struct SmartSettingsTab: View {
    @ObservedObject var controller: ClipDockController

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                GroupBox("Smart Features (All Optional)") {
                    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                        Toggle(isOn: Binding(
                            get: { controller.settings.enableOCR },
                            set: { val in controller.updateSettings { $0.enableOCR = val } }
                        )) {
                            VStack(alignment: .leading) {
                                Text("Background Image OCR (Apple Vision)")
                                Text("Extracts searchable text from copied screenshots on-device at low CPU priority.")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }

                        Toggle(isOn: Binding(
                            get: { controller.settings.enableCalculator },
                            set: { val in controller.updateSettings { $0.enableCalculator = val } }
                        )) {
                            VStack(alignment: .leading) {
                                Text("Instant Calculator")
                                Text("Shows a one-click calculated answer on copied math expressions (e.g. 240 * 1.18).")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }

                        Toggle(isOn: Binding(
                            get: { controller.settings.enableIDEAnchor },
                            set: { val in controller.updateSettings { $0.enableIDEAnchor = val } }
                        )) {
                            VStack(alignment: .leading) {
                                Text("IDE Source Anchors")
                                Text("Tags code copied from Xcode, VS Code, Cursor, or JetBrains with the source filename.")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }

                        Divider()

                        Toggle(isOn: Binding(
                            get: { controller.settings.enableLinkPreviews },
                            set: { val in controller.updateSettings { $0.enableLinkPreviews = val } }
                        )) {
                            VStack(alignment: .leading) {
                                Text("Fetch Link Titles & Favicons (Opt-in Network)")
                                Text("Off by default to stay 100% offline. Turn on to fetch page titles and icons for public links.")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }

                        Toggle(isOn: Binding(
                            get: { controller.settings.enableSpotlightIndex },
                            set: { val in controller.updateSettings { $0.enableSpotlightIndex = val } }
                        )) {
                            VStack(alignment: .leading) {
                                Text("Index Non-Sensitive Clips in macOS Spotlight")
                                Text("Find saved clips from Spotlight search. Sensitive items are never indexed.")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }

                        Toggle(isOn: Binding(
                            get: { controller.settings.enableUsageStats },
                            set: { val in
                                controller.updateSettings { $0.enableUsageStats = val }
                                controller.refreshMetadata()
                            }
                        )) {
                            VStack(alignment: .leading) {
                                Text("Local Usage Stats")
                                Text("Computes top apps and estimated time saved strictly on this Mac.")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }
                    }
                    .padding(Theme.Spacing.xs)
                }

                if controller.settings.enableUsageStats, let stats = controller.usageStats {
                    GroupBox("Local Usage Stats (On-Device Only)") {
                        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                            HStack(spacing: Theme.Spacing.lg) {
                                statPill(title: "Saved Clips", value: "\(stats.totalItems)")
                                statPill(title: "Reused Pastes", value: "\(stats.totalReuses)")
                                statPill(title: "Estimated Saved", value: stats.formattedTimeSaved)
                            }

                            if !stats.topApps.isEmpty {
                                Divider()
                                Text("Top Source Apps")
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                                ForEach(stats.topApps) { app in
                                    HStack {
                                        Text(app.appName).font(Theme.Typography.rowText)
                                        Spacer()
                                        Text("\(app.itemCount) clips")
                                            .font(Theme.Typography.metadata)
                                            .foregroundStyle(Theme.textSecondary)
                                    }
                                }
                            }
                        }
                        .padding(Theme.Spacing.xs)
                    }
                }

                GroupBox("Apple Shortcuts Integration") {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("ClipDock exposes native Shortcuts actions (sensitive items always excluded):")
                            .font(Theme.Typography.metadata)
                            .foregroundStyle(Theme.textSecondary)
                        Text("• Get Latest Clip  • Search ClipDock History  • Save Text to ClipDock")
                            .font(Theme.Typography.rowText)
                    }
                    .padding(Theme.Spacing.xs)
                }
            }
            .padding(Theme.Spacing.md)
        }
    }

    private func statPill(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.accent)
            Text(title)
                .font(Theme.Typography.metadata)
                .foregroundStyle(Theme.textSecondary)
        }
    }
}
