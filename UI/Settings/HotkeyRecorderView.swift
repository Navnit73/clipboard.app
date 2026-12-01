import AppKit
import ClipDockCore
import SwiftUI

public struct HotkeyRecorderView: View {
    @Binding var combo: HotkeyCombo
    @State private var isRecording = false
    @State private var monitor: Any?

    public init(combo: Binding<HotkeyCombo>) {
        _combo = combo
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: Theme.Spacing.xs) {
                Button {
                    if isRecording { stopRecording() } else { startRecording() }
                } label: {
                    Text(isRecording ? "Press shortcut…" : combo.displayString)
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .foregroundStyle(isRecording ? Theme.onAccent : Theme.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: Theme.Radius.button)
                                .fill(isRecording ? Theme.accent : Theme.surface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.Radius.button)
                                .stroke(isRecording ? Theme.accent : Theme.border, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Global shortcut recorder, currently \(combo.displayString)")

                if combo != .defaultOpenPanel {
                    Button("Reset") { combo = .defaultOpenPanel }
                        .buttonStyle(.bordered)
                }
            }

            if let conflict = HotkeyConflictChecker.conflictReason(for: combo) {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(Theme.warning)
                    Text(conflict)
                        .font(Theme.Typography.metadata)
                        .foregroundStyle(Theme.warning)
                }
                HStack(spacing: 6) {
                    Text("Try instead:")
                        .font(Theme.Typography.metadata)
                        .foregroundStyle(Theme.textSecondary)
                    ForEach(HotkeyConflictChecker.suggestedAlternatives(excluding: combo).prefix(3), id: \.self) { alt in
                        Button(alt.displayString) { combo = alt }
                            .font(.system(size: 11, design: .monospaced))
                            .buttonStyle(.bordered)
                    }
                }
            }
        }
        .onDisappear { stopRecording() }
    }

    private func startRecording() {
        stopRecording()
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { // Escape cancels
                stopRecording()
                return nil
            }
            let mods = HotkeyModifiers.from(eventFlags: event.modifierFlags.intersection(.deviceIndependentFlagsMask))
            guard !mods.isEmpty else { return nil }
            combo = HotkeyCombo(keyCode: UInt32(event.keyCode), modifiers: mods)
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }
}
