import AppKit
import ApplicationServices

// Where Shift + ←/→ or Shift + 1…9 sends the selected window.
enum SpaceTarget: Sendable {
    case relative(Int)  // -1 = the Space to the left, +1 = to the right
    case number(Int)    // 1-based, counting only normal (non-fullscreen) Spaces
}

// Moves a window to another Space by dragging it there. Since macOS 14.5 the
// SkyLight calls that move a window directly (CGSMoveWindowsToManagedSpace,
// SLSSetWindowListWorkspace) do nothing for any process but the Dock. The one
// path left is the one a person uses: hold the window by its title bar and
// switch Spaces with Ctrl+←/→; Mission Control carries the held window along.
@MainActor
enum SpaceMover {
    struct Plan {
        let window: WindowInfo
        let steps: Int
        let key: SpaceSwitchKey
        let fromSpace: CGSSpaceID
        let toSpace: CGSSpaceID
    }

    private static var busy = false

    // nil when the move is not possible; the caller keeps the switcher open.
    static func plan(_ window: WindowInfo, to target: SpaceTarget, on screen: NSScreen?) -> Plan? {
        guard !busy else { print("move: a move is already running"); return nil }
        guard !window.isMinimized else { print("move: window is minimized"); return nil }
        let homes = Spaces.spaceIDs(for: window.id)
        // A window on every Space (sticky) has nowhere to go.
        guard homes.count == 1, let from = homes.first else {
            print("move: window \(window.id) is on \(homes.count) Spaces")
            return nil
        }
        let all = Spaces.orderedSpaces(for: screen)
        guard let fromIndex = all.firstIndex(where: { $0.id == from }), !all[fromIndex].isFullscreen else {
            print("move: window's Space \(from) is not a normal Space of this display")
            return nil
        }
        let toIndex: Int
        switch target {
        case .relative(let step):
            // Skip fullscreen Spaces to find the next normal one.
            var i = fromIndex + step
            while all.indices.contains(i), all[i].isFullscreen { i += step }
            toIndex = i
        case .number(let n):
            let normal = all.indices.filter { !all[$0].isFullscreen }
            guard normal.indices.contains(n - 1) else { return nil }
            toIndex = normal[n - 1]
        }
        guard all.indices.contains(toIndex), toIndex != fromIndex else { return nil }
        // Ctrl+←/→ steps through fullscreen Spaces too, and a held window can't
        // enter one, so refuse a path that crosses one.
        let path = toIndex > fromIndex ? (fromIndex + 1)...toIndex : toIndex...(fromIndex - 1)
        guard !path.contains(where: { all[$0].isFullscreen }) else {
            print("move: a fullscreen Space is in the way")
            return nil
        }
        guard let key = SpaceSwitchKey.load(right: toIndex > fromIndex) else {
            print("move: the Mission Control 'Move left/right a space' shortcut is off")
            return nil
        }
        return Plan(window: window, steps: abs(toIndex - fromIndex), key: key,
                    fromSpace: from, toSpace: all[toIndex].id)
    }

    static func run(_ plan: Plan) {
        busy = true
        Task { @MainActor in
            await perform(plan)
            busy = false
        }
    }

    private static func perform(_ plan: Plan) async {
        let window = plan.window
        // The window must be in front, with its title bar uncovered; raising a
        // window on another Space also switches there first.
        let onCurrent = Spaces.reportedCurrentSpaceIDs().contains(plan.fromSpace)
        Windows.raise(window)
        await sleep(onCurrent ? 0.15 : 0.7)

        // Dragging a window that macOS tiled (Fill, or a half of the screen)
        // gives it back its size from before the tiling. Keep the frame to
        // put it back after the drop.
        let frame = Windows.axFrame(for: window)
        guard let grab = Windows.titleBarGrabPoint(for: window) else {
            print("move: no title bar point for window \(window.id)")
            return
        }
        let home = CGEvent(source: nil)?.location ?? grab
        let source = CGEventSource(stateID: .hidSystemState)

        mouse(.mouseMoved, at: grab, source)
        mouse(.leftMouseDown, at: grab, source)
        await sleep(0.05)
        mouse(.leftMouseDragged, at: CGPoint(x: grab.x + 1, y: grab.y), source)
        await sleep(0.15)
        let held = CGPoint(x: grab.x + 2, y: grab.y)
        mouse(.leftMouseDragged, at: held, source)
        await sleep(0.1)

        for _ in 0..<plan.steps {
            key(plan.key, down: true, source)
            key(plan.key, down: false, source)
            // Let the Space animation finish before the next step or the drop.
            await sleep(0.6)
        }

        mouse(.leftMouseUp, at: held, source)
        CGWarpMouseCursorPosition(home)
        CGAssociateMouseAndMouseCursorPosition(1)

        await sleep(0.2)
        if let frame, let after = Windows.axFrame(for: window), after != frame {
            print("move: frame changed \(frame) -> \(after); restoring")
            Windows.setFrame(frame, for: window)
        }
        let now = Spaces.spaceIDs(for: window.id)
        print("move: window \(window.id) \(plan.fromSpace) -> \(now.sorted()) (wanted \(plan.toSpace)) " +
              (now == [plan.toSpace] ? "OK" : "FAILED"))
    }

    // Explicit flags: the person is still holding Cmd and Shift, and those
    // must not combine with the synthetic events.
    private static func mouse(_ type: CGEventType, at point: CGPoint, _ source: CGEventSource?) {
        let event = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
        event?.flags = []
        event?.post(tap: .cghidEventTap)
    }

    private static func key(_ key: SpaceSwitchKey, down: Bool, _ source: CGEventSource?) {
        let event = CGEvent(keyboardEventSource: source, virtualKey: key.keyCode, keyDown: down)
        event?.flags = key.flags
        event?.post(tap: .cghidEventTap)
    }

    private static func sleep(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }
}

// The system shortcut for "Move left a space" (79) or "Move right a space"
// (81), as set in Keyboard Shortcuts → Mission Control. nil when it is off.
struct SpaceSwitchKey {
    let keyCode: CGKeyCode
    let flags: CGEventFlags

    static func load(right: Bool) -> SpaceSwitchKey? {
        let fallback = SpaceSwitchKey(keyCode: right ? 124 : 123, flags: [.maskControl, .maskSecondaryFn])
        guard let all = CFPreferencesCopyAppValue(
                  "AppleSymbolicHotKeys" as CFString, "com.apple.symbolichotkeys" as CFString
              ) as? [String: Any],
              let entry = all[right ? "81" : "79"] as? [String: Any]
        else { return fallback }
        if let enabled = entry["enabled"] as? Bool, !enabled { return nil }
        guard let value = entry["value"] as? [String: Any],
              let params = value["parameters"] as? [Int], params.count == 3
        else { return fallback }
        return SpaceSwitchKey(keyCode: CGKeyCode(params[1]), flags: CGEventFlags(rawValue: UInt64(params[2])))
    }
}
