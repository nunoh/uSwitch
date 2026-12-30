// Run: node omarchy/test-model.js
// SwitcherModel.js is a QML JS library; drop its pragma line and load it here.
const fs = require("fs")
const path = require("path")
const assert = require("assert")
const src = fs.readFileSync(path.join(__dirname, "nuno.uswitch/SwitcherModel.js"), "utf8").replace(/^\.pragma library\s*/, "")
const m = {}
new Function("module", src)(m)
const M = m.exports

const win = (address, workspaceId, extra) => Object.assign({
  address, workspaceId, workspaceName: String(workspaceId), monitor: "DP-1",
  minimized: false, minimizedFrom: -1, focusHistoryId: -1, title: address, appId: "app"
}, extra || {})

let failures = 0
function test(name, fn) {
  try { fn(); console.log("ok   " + name) } catch (e) { failures++; console.log("FAIL " + name + "\n     " + e.message) }
}

test("addresses are normalised and non-hex refused", () => {
  assert.strictEqual(M.normalizeAddress("abc123"), "0xabc123")
  assert.strictEqual(M.normalizeAddress("0xABC"), "0xabc")
  assert.strictEqual(M.normalizeAddress('0x1" }) os.execute("x'), "")
  assert.strictEqual(M.normalizeAddress(""), "")
})

test("minimized origin comes from the omarchy tag", () => {
  assert.strictEqual(M.minimizedFrom(["foo", "omarchy-minimized-from-3"]), 3)
  assert.strictEqual(M.minimizedFrom(["omarchy-minimized-from-12*"]), 12)
  assert.strictEqual(M.minimizedFrom([]), -1)
  assert.strictEqual(M.minimizedFrom(undefined), -1)
})

test("show-desktop origin comes from the desktop-hidden tag", () => {
  assert.strictEqual(M.desktopHiddenFrom(["foo", "desktop-hidden-from-2"]), 2)
  assert.strictEqual(M.desktopHiddenFrom(["desktop-hidden-focused", "desktop-hidden-from-14*"]), 14)
  assert.strictEqual(M.desktopHiddenFrom(["desktop-hidden-focused"]), -1)
  assert.strictEqual(M.desktopHiddenFrom(undefined), -1)
})

test("windows parked by show desktop are listed on their own workspace", () => {
  const ws = [win("0x1", 2, { desktopHidden: true, desktopHiddenFrom: 2 }), win("0x2", 3)]
  const sections = M.buildSections(ws, { workspaceId: 2 })
  assert.deepStrictEqual(sections[0].active.map(w => w.address), ["0x1"])
})

test("recency: active first, then seen order, then Hyprland focus history", () => {
  const ws = [win("0x1", 1, { focusHistoryId: 0 }), win("0x2", 1, { focusHistoryId: 2 }), win("0x3", 1, { focusHistoryId: 1 }), win("0x4", 1)]
  const order = M.orderByRecency(ws, ["0x2"], "0x1").map(w => w.address)
  assert.deepStrictEqual(order, ["0x1", "0x2", "0x3", "0x4"])
})

test("switcher lists the current workspace and its minimized windows only", () => {
  const ws = [
    win("0x1", 1), win("0x2", 2), win("0x3", 1),
    win("0x4", -99, { minimized: true, minimizedFrom: 1, workspaceName: "special:minimized" }),
    win("0x5", -99, { minimized: true, minimizedFrom: 2, workspaceName: "special:minimized" })
  ]
  const s = M.buildSections(ws, { overview: false, workspaceId: 1, monitor: "DP-1", mru: ["0x3", "0x1"], activeAddress: "0x3" })
  assert.strictEqual(s.length, 1)
  assert.deepStrictEqual(s[0].active.map(w => w.address), ["0x3", "0x1"])
  assert.deepStrictEqual(s[0].minimized.map(w => w.address), ["0x4"])
  const hidden = M.buildSections(ws, { overview: false, workspaceId: 1, mru: [], showMinimized: false })
  assert.strictEqual(hidden[0].minimized.length, 0)
})

test("overview groups by workspace in order, keeps empty ones, skips other monitors", () => {
  const ws = [win("0x1", 3), win("0x2", 1), win("0x9", 7, { monitor: "HDMI-1" })]
  const s = M.buildSections(ws, { overview: true, workspaceId: 1, monitor: "DP-1", workspaces: [{ id: 1, name: "1" }, { id: 2, name: "2" }, { id: 3, name: "3" }], mru: [] })
  assert.deepStrictEqual(s.map(x => x.workspaceId), [1, 2, 3])
  assert.ok(s[0].current && !s[1].current)
  assert.strictEqual(s[1].active.length, 0)
})

test("initial selection is the previous window of the current workspace", () => {
  const s = M.buildSections([win("0x1", 1), win("0x2", 1)], { workspaceId: 1, mru: ["0x1", "0x2"], activeAddress: "0x1" })
  assert.strictEqual(M.initialAddress(s), "0x2")
  const single = M.buildSections([win("0x1", 1)], { workspaceId: 1, mru: [] })
  assert.strictEqual(M.initialAddress(single), "0x1")
  const empty = M.buildSections([], { workspaceId: 1, mru: [] })
  assert.strictEqual(M.initialAddress(empty), "")
})

test("Tab skips minimized windows, arrows do not, both wrap", () => {
  const ws = [win("0x1", 1), win("0x2", 1), win("0x3", -99, { minimized: true, minimizedFrom: 1 })]
  const e = M.flatten(M.buildSections(ws, { workspaceId: 1, mru: ["0x1", "0x2"] }))
  assert.strictEqual(M.step(e, "0x2", 1, false), "0x1")
  assert.strictEqual(M.step(e, "0x2", 1, true), "0x3")
  assert.strictEqual(M.step(e, "0x1", -1, false), "0x2")
  assert.strictEqual(M.step([], "", 1, false), "")
})

test("number keys address the current workspace's tiles", () => {
  const s = M.buildSections([win("0x1", 1), win("0x2", 1)], { workspaceId: 1, mru: ["0x1", "0x2"] })
  assert.strictEqual(M.nthCurrent(s, 2), "0x2")
  assert.strictEqual(M.nthCurrent(s, 3), "")
})

test("touch moves an address to the front and bounds the list", () => {
  assert.deepStrictEqual(M.touch(["a", "b", "c"], "c", 10), ["c", "a", "b"])
  assert.deepStrictEqual(M.touch(["a", "b", "c"], "d", 2), ["d", "a"])
})

test("titles are one bounded plain line", () => {
  assert.strictEqual(M.displayTitle("a\nb\tc", "x"), "a b c")
  assert.strictEqual(M.displayTitle("", "fallback"), "fallback")
  assert.strictEqual(M.displayTitle("x".repeat(500)).length, 300)
})

const measures = (overview) => ({
  overview, maxWidth: 1000, slotWidth: s => 200 * s, slotHeight: s => 150 * s, otherScale: 0.5,
  tileGap: 0, minimizedSize: 30, minimizedGap: 8, minimizedTop: 16,
  inset: 10, headerHeight: 20, emptyHeight: 15, spacing: 8
})
const section = (workspaceId, current, active, minimized) => ({
  workspaceId, current, active: Array(active).fill({}), minimized: Array(minimized || 0).fill({})
})

test("the grid wraps and centers each row", () => {
  assert.deepStrictEqual(M.gridPosition(0, 3, 2, 100, 50, 10, 400, false), { x: 95, y: 0 })
  assert.deepStrictEqual(M.gridPosition(2, 3, 2, 100, 50, 10, 400, false), { x: 150, y: 60 })
  assert.deepStrictEqual(M.gridPosition(0, 3, 2, 100, 50, 10, 400, true), { x: 205, y: 0 })
})

test("showing the other workspaces leaves the current tiles in place", () => {
  const tilesY = (sections, overview) => {
    const layout = M.layoutSections(sections, measures(overview))
    const p = M.placePanel(layout, 1080, 60, 20)
    assert.ok(p.y >= 60 && p.y + p.height <= 1020, "stays on the screen")
    return p.y + 20 + layout.current.bodyY - p.scrollY
  }
  const current = section(2, true, 3, 1)
  const plain = tilesY([current], false)
  assert.strictEqual(tilesY([section(1, false, 2), current, section(3, false, 0)], true), plain)
  // Too tall for the screen: it scrolls to the same place.
  const many = n => Array.from({ length: n }, (_, i) => section(10 + i, false, 2))
  assert.strictEqual(tilesY([...many(8), current, ...many(8)], true), plain)
})

process.exit(failures ? 1 : 0)
