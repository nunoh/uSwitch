import AppKit
import SwiftUI

enum SettingsTab: String, CaseIterable {
    case general = "General"
    case appearance = "Appearance"

    var icon: String {
        switch self {
        case .general: return "gearshape"
        case .appearance: return "paintbrush"
        }
    }
}

@MainActor
final class SettingsWindow {
    fileprivate static let size = NSSize(width: 370, height: 532)
    private let onShowAbout: () -> Void
    private var window: NSWindow?

    init(onShowAbout: @escaping () -> Void = {}) {
        self.onShowAbout = onShowAbout
    }

    // `tab` applies only when the window is first created.
    func show(tab: SettingsTab = .general) {
        presentSingleton(
            &window,
            title: "uSwitch Settings",
            size: Self.size,
            styleMask: [.titled, .closable, .fullSizeContentView],
            // An overlay does not add to the layout size. Otherwise SwiftUI
            // makes the window taller by the height of the title bar.
            rootView: Color.clear
                .overlay(alignment: .top) {
                    SettingsView(settings: .shared, tab: tab, onShowAbout: onShowAbout)
                }
                .ignoresSafeArea()
        )
        // The tabs and the preview reach the top edge of the window.
        window?.titlebarAppearsTransparent = true
        window?.titleVisibility = .hidden
    }
}

private struct SettingsView: View {
    @ObservedObject var settings: Settings
    @State var tab: SettingsTab
    let onShowAbout: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            switch tab {
            case .general: GeneralTab(settings: settings)
            case .appearance: AppearanceTab(settings: settings)
            }
            Spacer(minLength: 0)
            HStack {
                Button("About uSwitch", action: onShowAbout)
                    .buttonStyle(.link)
                    .font(.system(size: 11))
                    .padding(.leading, 12)
                Spacer()
                Button("Reset to Defaults") { settings.resetToDefaults() }
                    .controlSize(.small)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 14)
        }
        .overlay(alignment: .top) {
            TabSwitcher(selection: $tab).padding(.top, 10)
        }
        .font(.system(size: 12))
        .frame(width: SettingsWindow.size.width, height: SettingsWindow.size.height)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

private struct TabSwitcher: View {
    @Binding var selection: SettingsTab

    var body: some View {
        HStack(spacing: 2) {
            ForEach(SettingsTab.allCases, id: \.self) { tab in
                let selected = tab == selection
                Button { selection = tab } label: {
                    HStack(spacing: 5) {
                        Image(systemName: tab.icon).font(.system(size: 11))
                        Text(tab.rawValue).fontWeight(.medium)
                    }
                    .foregroundStyle(selected ? .primary : .secondary)
                    .frame(width: 102, height: 24)
                    .background(Capsule().fill(Color.primary.opacity(selected ? 0.15 : 0)))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Capsule().fill(.regularMaterial))
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.1)))
    }
}

// Everything that is not about how the overlay looks.
private struct GeneralTab: View {
    @ObservedObject var settings: Settings
    @ObservedObject private var updates = UpdateChecker.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SettingsSection("Shortcuts") {
                HotkeyRow(title: "Current Space", hotkey: $settings.primaryHotkey)
                RowDivider()
                HotkeyRow(title: "All Spaces", hotkey: $settings.overviewHotkey)
            }
            SettingsSection("Behavior") {
                SwitchRow(title: "Show minimized windows", isOn: $settings.minimizedShown)
                RowDivider()
                SwitchRow(title: "Include them when cycling", note: "Fn always steps through them", isOn: $settings.minimizedInCycle)
                    .disabled(!settings.minimizedShown)
                RowDivider()
                SliderRow(
                    title: "Flick delay",
                    note: "Faster taps skip the popup",
                    value: $settings.flickDelay,
                    range: 0...0.3,
                    step: 0.01,
                    display: settings.flickDelay == 0 ? "Off" : String(format: "%.2fs", settings.flickDelay)
                )
            }
            SettingsSection("Updates") {
                SettingsRow(title: updates.versionLabel) {
                    Button("Check for Updates") { updates.checkForUpdates() }
                        .controlSize(.small)
                        .disabled(!updates.isReleaseBuild)
                }
                RowDivider()
                // One switch for both the daily check and the install.
                SwitchRow(title: "Install updates automatically", note: "Checks daily, installs when you quit", isOn: Binding(
                    get: { updates.checksAutomatically && updates.downloadsAutomatically },
                    set: {
                        updates.setAutomaticChecks($0)
                        updates.setAutomaticDownloads($0)
                    }
                ))
                RowDivider()
                SwitchRow(title: "Receive beta updates", note: "New features first, maybe with bugs", isOn: Binding(
                    get: { updates.receivesBetas },
                    set: { updates.setReceivesBetas($0) }
                ))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 52)
    }
}

// The appearance controls, under the live preview they affect.
private struct AppearanceTab: View {
    @ObservedObject var settings: Settings

    var body: some View {
        VStack(spacing: 16) {
            OverlayPreview(settings: settings)
                .padding(.top, 46)
                .padding(.bottom, 10)
                .background(PreviewBackdrop())
                .clipped()

            SettingsSection("Thumbnails") {
                SliderRow(
                    title: "Size",
                    accessibilityLabel: "Thumbnail size",
                    value: $settings.thumbnailScale,
                    range: Settings.thumbnailScaleRange,
                    step: 0.02,
                    display: "\(Int((settings.thumbnailScale * 100).rounded()))%"
                )
                RowDivider()
                SliderRow(
                    title: "Other Spaces",
                    value: $settings.otherSpaceScale,
                    range: 0.5...1.0,
                    step: 0.02,
                    display: "\(Int((settings.otherSpaceScale * 100).rounded()))%"
                )
                RowDivider()
                SliderRow(
                    title: "Minimized icon opacity",
                    value: $settings.minimizedIconOpacity,
                    range: 0.2...1.0,
                    step: 0.05,
                    display: "\(Int((settings.minimizedIconOpacity * 100).rounded()))%"
                )
            }
            .padding(.horizontal, 16)
        }
    }
}

// MARK: - Building blocks

private struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, 12)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 0) { content }
                .padding(.horizontal, 12)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.055)))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.primary.opacity(0.06)))
        }
    }
}

private struct RowDivider: View {
    var body: some View { Divider().opacity(0.7) }
}

private struct SettingsRow<Control: View>: View {
    let title: String
    var note: String?
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                if let note {
                    Text(note)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            control
        }
        .frame(height: note == nil ? 34 : 44)
    }
}

private struct SwitchRow: View {
    let title: String
    var note: String?
    @Binding var isOn: Bool

    var body: some View {
        SettingsRow(title: title, note: note) {
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
        }
    }
}

private struct SliderRow: View {
    let title: String
    var note: String?
    var accessibilityLabel: String?
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let display: String

    // Rounds here, because Slider's own `step` draws a tick for each value.
    private var stepped: Binding<Double> {
        Binding(
            get: { value },
            set: { value = min(max(($0 / step).rounded() * step, range.lowerBound), range.upperBound) }
        )
    }

    var body: some View {
        SettingsRow(title: title, note: note) {
            Slider(value: stepped, in: range) { Text(accessibilityLabel ?? title) }
                .labelsHidden()
                .controlSize(.mini)
                .frame(width: 100)
            Text(display)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .frame(width: 36, alignment: .trailing)
        }
    }
}

private struct Keycaps: View {
    let keys: [String]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                Text(key)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .padding(.horizontal, key.count > 1 ? 6 : 0)
                    .frame(minWidth: 20, minHeight: 20)
                    .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.12)))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color.primary.opacity(0.14)))
            }
        }
    }
}

// A button that turns into a shortcut recorder: click, then press the keys.
private struct HotkeyRow: View {
    let title: String
    @Binding var hotkey: Hotkey
    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        SettingsRow(title: title) {
            Button { recording ? stop() : start() } label: {
                Keycaps(keys: recording ? ["Press keys…"] : hotkey.keycaps)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Click to change the shortcut")
            .accessibilityLabel("\(title) shortcut")
            .accessibilityValue(recording ? "Press keys" : hotkey.displayString)
        }
        .onDisappear { stop() }
    }

    private func start() {
        recording = true
        HotkeyRecorder.isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { event in
            // Esc cancels without changing the shortcut.
            if event.keyCode == 53 {
                stop()
                return nil
            }
            // A shortcut needs a modifier; keep waiting for a valid one.
            if let captured = Hotkey.from(event) {
                hotkey = captured
                stop()
            }
            return nil
        }
    }

    private func stop() {
        guard recording || monitor != nil else { return }
        recording = false
        HotkeyRecorder.isRecording = false
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
