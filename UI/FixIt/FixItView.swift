import ClipDockCore
import SwiftUI

/// "Not working?" Fix-it diagnostics screen matching PRD Sections 4O & 8.
public struct FixItView: View {
    @ObservedObject var controller: ClipDockController
    @State private var checks: [DiagnosticCheck] = []
    @State private var copiedNotice = false

    public init(controller: ClipDockController) {
        self.controller = controller
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Not working? Let's check.")
                        .font(.system(size: 17, weight: .semibold))
                    Text("Live health check of capture, permissions, shortcuts, and app signature.")
                        .font(Theme.Typography.metadata)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                Button {
                    refresh()
                } label: {
                    Label("Re-check", systemImage: "arrow.clockwise")
                }
            }

            ScrollView {
                VStack(spacing: Theme.Spacing.xs) {
                    ForEach(checks) { check in
                        HStack(alignment: .top, spacing: Theme.Spacing.sm) {
                            statusIcon(check.status)
                                .font(.system(size: 16))
                                .padding(.top, 2)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(check.title)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Theme.textPrimary)
                                Text(check.detail)
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            Spacer()
                            if let fixTitle = check.fixTitle {
                                Button(fixTitle) { performFix(for: check.id) }
                                    .buttonStyle(.borderedProminent)
                                    .tint(Theme.accent)
                            }
                        }
                        .padding(Theme.Spacing.sm)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card).stroke(Theme.border, lineWidth: 1))
                    }
                }
            }

            HStack {
                Button {
                    controller.copyDiagnosticsReport()
                    copiedNotice = true
                } label: {
                    Label(copiedNotice ? "Diagnostics Copied" : "Copy Diagnostics", systemImage: copiedNotice ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(.bordered)

                Text("No clipboard content is included.")
                    .font(Theme.Typography.metadata)
                    .foregroundStyle(Theme.textTertiary)

                Spacer()
            }
        }
        .padding(Theme.Spacing.md)
        .frame(width: 540, height: 420)
        .background(Theme.background)
        .onAppear { refresh() }
    }

    @ViewBuilder
    private func statusIcon(_ status: DiagnosticStatus) -> some View {
        switch status {
        case .ok:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.success)
        case .warning:
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.warning)
        case .error:
            Image(systemName: "xmark.octagon.fill").foregroundStyle(Theme.danger)
        }
    }

    private func refresh() {
        copiedNotice = false
        checks = controller.diagnosticChecks()
    }

    private func performFix(for checkID: String) {
        switch checkID {
        case "capture":
            if controller.isPaused {
                controller.togglePause()
            } else {
                controller.monitor.start()
            }
        case "accessibility", "signature":
            _ = AccessibilityPermission.requestPrompt()
            AccessibilityPermission.openSystemSettings()
        case "hotkey":
            if let fallback = HotkeyConflictChecker.suggestedAlternatives(excluding: controller.settings.panelHotkey).first {
                controller.updateSettings { $0.panelHotkey = fallback }
            }
        default:
            break
        }
        refresh()
    }
}
