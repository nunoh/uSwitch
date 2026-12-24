import AppKit
import ApplicationServices
import SwiftUI
// usage: win set ID x y w h | min ID | unmin ID | quit APPNAME | space left|right | curspace
//            | onscreen ID | idof APPNAME [TITLE] | backdrop
//            | hide-except APP,APP FILE | unhide FILE | raise ID | spaces
//            | menu APP MENU ITEM
// Places and controls the demo windows. Window IDs are CGWindowIDs.
@_silgen_name("_AXUIElementGetWindow") func _AXUIElementGetWindow(_ e: AXUIElement, _ id: UnsafeMutablePointer<CGWindowID>) -> AXError
@_silgen_name("CGSMainConnectionID") func CGSMainConnectionID() -> Int32
@_silgen_name("CGSCopyManagedDisplaySpaces") func CGSCopyManagedDisplaySpaces(_ c: Int32) -> CFArray?
let a = Array(CommandLine.arguments.dropFirst())
func list(_ o: CGWindowListOption) -> [[String: Any]] { CGWindowListCopyWindowInfo(o, 0) as! [[String: Any]] }
func ax(_ id: CGWindowID) -> AXUIElement {
  guard let w = list(.optionAll).first(where: { $0["kCGWindowNumber"] as? CGWindowID == id }) else { print("no window \(id)"); exit(1) }
  let app = AXUIElementCreateApplication(w["kCGWindowOwnerPID"] as! pid_t)
  // A new window can take a moment to show up in the app's AX tree.
  for _ in 0..<30 {
    var v: CFTypeRef?; AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &v)
    for e in (v as? [AXUIElement]) ?? [] { var n: CGWindowID = 0; if _AXUIElementGetWindow(e, &n) == .success, n == id { return e } }
    usleep(100_000)
  }
  print("no AX window \(id)"); exit(1)
}
switch a[0] {
case "set":
  let e = ax(CGWindowID(a[1])!)
  var p = CGPoint(x: Double(a[2])!, y: Double(a[3])!), s = CGSize(width: Double(a[4])!, height: Double(a[5])!)
  for _ in 0..<2 {
    AXUIElementSetAttributeValue(e, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &p)!)
    AXUIElementSetAttributeValue(e, kAXSizeAttribute as CFString, AXValueCreate(.cgSize, &s)!)
  }
case "min": print("min", AXUIElementSetAttributeValue(ax(CGWindowID(a[1])!), kAXMinimizedAttribute as CFString, kCFBooleanTrue).rawValue)
case "unmin": print("unmin", AXUIElementSetAttributeValue(ax(CGWindowID(a[1])!), kAXMinimizedAttribute as CFString, kCFBooleanFalse).rawValue)
case "quit": NSWorkspace.shared.runningApplications.filter { $0.localizedName == a[1] }.forEach { $0.terminate() }
case "space":
  let src = CGEventSource(stateID: .hidSystemState), key: CGKeyCode = a[1] == "left" ? 123 : 124
  let f: CGEventFlags = [.maskControl, .maskSecondaryFn, .maskNumericPad]
  func p(_ k: CGKeyCode, _ d: Bool, _ fl: CGEventFlags, _ mod: Bool) { let e = CGEvent(keyboardEventSource: src, virtualKey: k, keyDown: d)!; if mod { e.type = .flagsChanged }; e.flags = fl; e.post(tap: .cghidEventTap); usleep(40_000) }
  p(59, true, .maskControl, true); p(key, true, f, false); p(key, false, f, false); p(59, false, [], true)
case "curspace": print(((CGSCopyManagedDisplaySpaces(CGSMainConnectionID()) as! [[String: Any]])[0]["Current Space"] as! [String: Any])["ManagedSpaceID"]!)
case "onscreen": print(list(.optionOnScreenOnly).contains { $0["kCGWindowNumber"] as? CGWindowID == CGWindowID(a[1])! } ? "yes" : "no")
case "idof":
  let m = list(.optionOnScreenOnly).first { ($0["kCGWindowLayer"] as! Int) == 0 && $0["kCGWindowOwnerName"] as? String == a[1] && (a.count < 3 || ($0["kCGWindowName"] as? String ?? "").contains(a[2])) }
  print(m.map { "\($0["kCGWindowNumber"]!)" } ?? "")
case "backdrop":
  MainActor.assumeIsolated {
    NSApplication.shared.setActivationPolicy(.accessory)
    let w = NSWindow(contentRect: NSScreen.main!.frame, styleMask: .borderless, backing: .buffered, defer: false)
    w.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
    w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]; w.ignoresMouseEvents = true
    w.contentView = NSHostingView(rootView: LinearGradient(colors: [Color(red: 0.23, green: 0.36, blue: 0.85), Color(red: 0.36, green: 0.26, blue: 0.72), Color(red: 0.17, green: 0.11, blue: 0.36)], startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea())
    w.orderFrontRegardless()
  }
  NSApplication.shared.run()
case "raise":
  // Brings one window to the front, so the switcher lists the windows in a known order.
  let id = CGWindowID(a[1])!
  let pid = list(.optionAll).first { $0["kCGWindowNumber"] as? CGWindowID == id }!["kCGWindowOwnerPID"] as! pid_t
  NSRunningApplication(processIdentifier: pid)?.activate()
  usleep(150_000)
  AXUIElementPerformAction(ax(id), kAXRaiseAction as CFString)
case "menu":
  // Picks a menu item through Accessibility, e.g. menu Safari Window "Move Tab to New Window".
  guard let app = NSWorkspace.shared.runningApplications.first(where: { $0.localizedName == a[1] }) else { print("no app \(a[1])"); exit(1) }
  func kids(_ e: AXUIElement) -> [AXUIElement] { var v: CFTypeRef?; AXUIElementCopyAttributeValue(e, kAXChildrenAttribute as CFString, &v); return v as? [AXUIElement] ?? [] }
  func title(_ e: AXUIElement) -> String { var v: CFTypeRef?; AXUIElementCopyAttributeValue(e, kAXTitleAttribute as CFString, &v); return v as? String ?? "" }
  var bar: CFTypeRef?
  AXUIElementCopyAttributeValue(AXUIElementCreateApplication(app.processIdentifier), kAXMenuBarAttribute as CFString, &bar)
  guard let menu = kids(bar as! AXUIElement).first(where: { title($0) == a[2] }).flatMap({ kids($0).first }),
        let item = kids(menu).first(where: { title($0) == a[3] }) else { print("no menu item \(a[2]) > \(a[3])"); exit(1) }
  exit(AXUIElementPerformAction(item, kAXPressAction as CFString) == .success ? 0 : 1)
case "find":
  // Prints the centre "x,y" of the first element in APP's windows whose title,
  // description or value is TEXT, e.g. find uswitch Appearance.
  guard let app = NSWorkspace.shared.runningApplications.first(where: { $0.localizedName == a[1] }) else { print("no app \(a[1])"); exit(1) }
  func attr(_ e: AXUIElement, _ k: String) -> CFTypeRef? { var v: CFTypeRef?; AXUIElementCopyAttributeValue(e, k as CFString, &v); return v }
  func search(_ e: AXUIElement, _ depth: Int) -> AXUIElement? {
    for k in [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute] where (attr(e, k) as? String) == a[2] { return e }
    guard depth < 40 else { return nil }
    for c in attr(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] { if let f = search(c, depth + 1) { return f } }
    return nil
  }
  guard let hit = search(AXUIElementCreateApplication(app.processIdentifier), 0) else { print("no element \(a[2])"); exit(1) }
  var pos = CGPoint.zero, size = CGSize.zero
  AXValueGetValue(attr(hit, kAXPositionAttribute) as! AXValue, .cgPoint, &pos)
  AXValueGetValue(attr(hit, kAXSizeAttribute) as! AXValue, .cgSize, &size)
  print("\(Int(pos.x + size.width / 2)),\(Int(pos.y + size.height / 2))")
case "close":
  // Presses the close button of a window.
  var b: CFTypeRef?
  AXUIElementCopyAttributeValue(ax(CGWindowID(a[1])!), kAXCloseButtonAttribute as CFString, &b)
  guard let button = b else { print("no close button"); exit(1) }
  exit(AXUIElementPerformAction(button as! AXUIElement, kAXPressAction as CFString) == .success ? 0 : 1)
case "spaces":
  // Prints the position of the current Space (from 1) and the number of Spaces.
  let d = (CGSCopyManagedDisplaySpaces(CGSMainConnectionID()) as! [[String: Any]])[0]
  let cur = (d["Current Space"] as! [String: Any])["ManagedSpaceID"] as! Int
  let ids = (d["Spaces"] as! [[String: Any]]).map { $0["ManagedSpaceID"] as! Int }
  print(ids.firstIndex(of: cur)! + 1, ids.count)
case "hide-except":
  // Hides every other app, so uSwitch leaves its windows out of the clips.
  // FILE keeps the list, so "unhide FILE" can show them again.
  let keep = Set(a[1].split(separator: ",").map(String.init) + ["uSwitch", "uswitch"])
  let apps = NSWorkspace.shared.runningApplications.filter {
    $0.activationPolicy == .regular && !$0.isHidden && !keep.contains($0.localizedName ?? "")
  }
  // Adds to FILE, so a second call (for an app that came back) keeps the first list.
  let before = (try? String(contentsOfFile: a[2], encoding: .utf8)) ?? ""
  let ids = Set(before.split(separator: "\n").map(String.init) + apps.compactMap { $0.bundleIdentifier })
  try! ids.sorted().joined(separator: "\n").write(toFile: a[2], atomically: true, encoding: .utf8)
  for app in apps { print("hide", app.localizedName ?? "?", app.hide()) }
case "unhide":
  let ids = Set(((try? String(contentsOfFile: a[1], encoding: .utf8)) ?? "").split(separator: "\n").map(String.init))
  for app in NSWorkspace.shared.runningApplications where ids.contains(app.bundleIdentifier ?? "") { print("unhide", app.localizedName ?? "?", app.unhide()) }
default: exit(1)
}
