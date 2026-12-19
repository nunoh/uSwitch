import AppKit
import ApplicationServices
@_silgen_name("CGSMainConnectionID") func CGSMainConnectionID() -> Int32
@_silgen_name("CGSCopyManagedDisplaySpaces") func CGSCopyManagedDisplaySpaces(_ c: Int32) -> CFArray?
@_silgen_name("CGSCopySpacesForWindows") func CGSCopySpacesForWindows(_ c: Int32,_ m: Int32,_ w: CFArray) -> CFArray?
print("accessibility", AXIsProcessTrusted(), "screenRecording", CGPreflightScreenCaptureAccess(), "postEvents", CGPreflightPostEventAccess())
let c = CGSMainConnectionID()
for d in CGSCopyManagedDisplaySpaces(c) as! [[String: Any]] {
  let cur = (d["Current Space"] as! [String: Any])["ManagedSpaceID"]!
  print("display current", cur, "spaces", (d["Spaces"] as! [[String: Any]]).map { "\($0["ManagedSpaceID"]!) type \($0["type"]!)" })
}
for s in NSScreen.screens { print("screen", s.frame, s.backingScaleFactor) }
for w in CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], 0) as! [[String: Any]] where (w["kCGWindowLayer"] as! Int) == 0 {
  let b = CGRect(dictionaryRepresentation: w["kCGWindowBounds"] as! CFDictionary)!
  let sp = CGSCopySpacesForWindows(c, 7, [w["kCGWindowNumber"]!] as CFArray) as? [Int] ?? []
  guard b.width > 100, b.height > 100, !sp.isEmpty else { continue }
  print(w["kCGWindowNumber"]!, w["kCGWindowOwnerName"] ?? "", "|", w["kCGWindowName"] ?? "", "|", b, "spaces", sp, "onscreen", w["kCGWindowIsOnscreen"] ?? 0)
}
print("frontmost", NSWorkspace.shared.frontmostApplication?.localizedName ?? "")
