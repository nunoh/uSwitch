import AppKit
import SwiftUI

// Captures the Settings screenshots for the README. Run it through
// scripts/gen-settings-shots.sh. The window sits below the desktop picture, so
// nothing shows up on screen.

// MARK: - Stand-ins for app code that needs Sparkle or a visible window

@MainActor
final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()
    @Published var checksAutomatically = true
    @Published var downloadsAutomatically = true
    @Published var receivesBetas = false
    func setAutomaticChecks(_ on: Bool) { checksAutomatically = on }
    func setAutomaticDownloads(_ on: Bool) { downloadsAutomatically = on }
    func setReceivesBetas(_ on: Bool) { receivesBetas = on }
}

// Draws as the active window without taking the keyboard focus.
final class ActiveLookWindow: NSWindow {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
    // AppKit asks these private getters before it draws the controls.
    @objc var hasKeyAppearance: Bool { true }
    @objc var hasMainAppearance: Bool { true }
    @objc var _hasActiveAppearance: Bool { true }
    @objc var _hasKeyAppearance: Bool { true }
    @objc var _hasMainAppearance: Bool { true }
}

extension View {
    // Blue accent and live glass, whatever the recording Mac is set to.
    @ViewBuilder func demoLook() -> some View {
        let view = accentColor(.blue)
            .environment(\.colorScheme, .dark)
            .environment(\.controlActiveState, .key)
            .environment(\._accessibilityReduceTransparency, false)
        if #available(macOS 15, *) {
            view.materialActiveAppearance(.active)
        } else {
            view
        }
    }
}

@MainActor
func presentSingleton<V: View>(
    _ window: inout NSWindow?, title: String, size: NSSize,
    styleMask: NSWindow.StyleMask, rootView: V
) {
    let w = ActiveLookWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: styleMask, backing: .buffered, defer: false)
    w.title = title
    w.contentView = NSHostingView(rootView: rootView.demoLook())
    hideBelowDesktop(w)
    window = w
}

@MainActor
func hideBelowDesktop(_ window: NSWindow) {
    window.isReleasedWhenClosed = false
    window.ignoresMouseEvents = true
    window.appearance = NSAppearance(named: .darkAqua)
    window.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopWindow)) - 1)
    window.setFrameOrigin(NSScreen.main?.frame.origin ?? .zero)
    window.orderFrontRegardless()
}

// MARK: - Capture

@MainActor
func pump(_ seconds: TimeInterval) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }

@MainActor
func savePNG(of window: NSWindow, to url: URL) {
    guard let image = CGWindowListCreateImage(
        .null, .optionIncludingWindow, CGWindowID(window.windowNumber),
        [.boundsIgnoreFraming, .bestResolution]
    ), let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { fatalError("capture failed") }
    try! data.write(to: url)
}

@MainActor
func captureSettings() {
    Settings.shared.resetToDefaults()
    let settings = SettingsWindow()
    settings.show()
    guard let window = NSApp.windows.first(where: { $0.title == "uSwitch Settings" }) else { fatalError("no settings window") }
    pump(1)
    savePNG(of: window, to: out.appendingPathComponent("settings-general.png"))
    func tabPicker(in view: NSView) -> NSSegmentedControl? {
        (view as? NSSegmentedControl) ?? view.subviews.lazy.compactMap(tabPicker).first
    }
    guard let tabs = window.contentView?.superview.flatMap(tabPicker) else { fatalError("no tab picker") }
    tabs.selectedSegment = 1
    tabs.sendAction(tabs.action, to: tabs.target)
    pump(1)
    savePNG(of: window, to: out.appendingPathComponent("settings-appearance.png"))
    window.orderOut(nil)
}

let out = URL(fileURLWithPath: CommandLine.arguments[1])
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.finishLaunching()
MainActor.assumeIsolated {
    captureSettings()
}
