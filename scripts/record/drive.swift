import AppKit
// usage: drive step step ...
//   keys:   cmd+ cmd- opt+ opt- tab s m q w comma 1-4 fn esc home
//   checks: front:APP order:APP,APP gone:APP check
//   other:  wait:SECONDS park click:X,Y
// Modifiers are always released at the end. Letter keys need an open overlay.
setbuf(stdout, nil)
let src = CGEventSource(stateID: .hidSystemState)
var flags: CGEventFlags = []
let t0 = Date()
func log(_ s: String) { print(String(format: "%.3f %@", Date().timeIntervalSince1970, s)) }
func post(_ code: CGKeyCode, _ down: Bool, modifier: Bool = false) {
  let e = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: down)!
  if modifier { e.type = .flagsChanged }
  e.flags = flags
  e.post(tap: .cghidEventTap)
}
func modifier(_ code: CGKeyCode, _ flag: CGEventFlags, _ down: Bool) {
  if down { flags.insert(flag) } else { flags.remove(flag) }
  post(code, down, modifier: true)
}
func overlayOpen() -> Bool {
  let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], 0) as! [[String: Any]]
  return list.contains {
    ($0["kCGWindowOwnerName"] as? String ?? "").lowercased() == "uswitch"
      && ($0["kCGWindowLayer"] as! Int) == Int(CGWindowLevelForKey(.popUpMenuWindow))
      && ($0["kCGWindowAlpha"] as? Double ?? 0) > 0
  }
}
func list0() -> [String] { (CGWindowListCopyWindowInfo([.optionOnScreenOnly], 0) as! [[String: Any]]).filter { ($0["kCGWindowLayer"] as! Int) == 0 }.compactMap { $0["kCGWindowOwnerName"] as? String } }
func releaseAll() { if flags.contains(.maskCommand) { modifier(55, .maskCommand, false) }; if flags.contains(.maskAlternate) { modifier(58, .maskAlternate, false) } }
func tap(_ code: CGKeyCode) { post(code, true); usleep(50_000); post(code, false) }
// Esc goes only to an open switcher. Sent to a terminal, it would stop the
// program that runs this script.
func cancel() { if overlayOpen() { tap(53) } }
for step in CommandLine.arguments.dropFirst() {
  if step.hasPrefix("wait:") { usleep(UInt32(Double(step.dropFirst(5))! * 1e6)); continue }
  if ["s", "m", "fn", "q", "w", "comma", "1", "2", "3", "4", "esc"].contains(step), !overlayOpen() {
    log("ABORT overlay not open before \(step)"); releaseAll(); exit(2)
  }
  // Exact front-to-back order of the open windows, so Q and W hit the right one.
  if step.hasPrefix("order:") {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], 0) as! [[String: Any]]
    let names = list.filter { w in
      let b = CGRect(dictionaryRepresentation: w["kCGWindowBounds"] as! CFDictionary)!
      return (w["kCGWindowLayer"] as! Int) == 0 && b.width > 100 && b.height > 100
    }.map { $0["kCGWindowOwnerName"] as? String ?? "?" }.joined(separator: ",")
    log("order \(names)")
    if names != String(step.dropFirst(6)) { log("ABORT wrong order front="); cancel(); releaseAll(); exit(4) }
    continue
  }
  if step.hasPrefix("gone:") {
    let name = String(step.dropFirst(5))
    if list0().contains(name) { log("ABORT \(name) still open front="); cancel(); releaseAll(); exit(5) }
    continue
  }
  if ["q", "w"].contains(step) {
    let p = CGEvent(source: nil)!.location
    if abs(p.x - 1436) > 3 || abs(p.y - 640) > 3 { log("ABORT mouse moved front="); cancel(); releaseAll(); exit(6) }
  }
  if step.hasPrefix("front:") {
    let now = { NSWorkspace.shared.frontmostApplication?.localizedName ?? "?" }
    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], 0) as! [[String: Any]]
    let top = list.first { ($0["kCGWindowLayer"] as! Int) == 0 }
    let name = top?["kCGWindowOwnerName"] as? String ?? "?"
    log("front=\(now()) top=\(name)")
    if name.lowercased() != step.dropFirst(6).lowercased() { log("ABORT wrong front"); releaseAll(); exit(3) }
    continue
  }
  if step.hasPrefix("click:") {
    let xy = step.dropFirst(6).split(separator: ",").map { Double($0)! }
    let p = CGPoint(x: xy[0], y: xy[1])
    // Glide there, so the viewer can follow the pointer.
    let from = CGEvent(source: nil)?.location ?? p
    for i in 1...20 {
      let t = Double(i) / 20, e = t * t * (3 - 2 * t)
      let q = CGPoint(x: from.x + (p.x - from.x) * e, y: from.y + (p.y - from.y) * e)
      CGEvent(mouseEventSource: src, mouseType: .mouseMoved, mouseCursorPosition: q, mouseButton: .left)!.post(tap: .cghidEventTap)
      usleep(18_000)
    }
    log("click")
    for type in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
      CGEvent(mouseEventSource: src, mouseType: type, mouseCursorPosition: p, mouseButton: .left)!.post(tap: .cghidEventTap)
      usleep(60_000)
    }
    continue
  }
  log(step)
  switch step {
  case "park": CGWarpMouseCursorPosition(CGPoint(x: 1436, y: 640))
  case "home": tap(115)
  case "cmd+": modifier(55, .maskCommand, true)
  case "cmd-": modifier(55, .maskCommand, false)
  case "opt+": modifier(58, .maskAlternate, true)
  case "opt-": modifier(58, .maskAlternate, false)
  case "tab": tap(48)
  case "s": tap(1)
  case "m": tap(46)
  case "q": tap(12)
  case "w": tap(13)
  case "1": tap(18)
  case "2": tap(19)
  case "3": tap(20)
  case "4": tap(21)
  case "esc": tap(53)
  case "comma": tap(43)
  case "fn": modifier(63, .maskSecondaryFn, true); usleep(60_000); modifier(63, .maskSecondaryFn, false)
  case "check": log("overlay open = \(overlayOpen())")
  default: log("unknown \(step)"); releaseAll(); exit(1)
  }
}
releaseAll()
