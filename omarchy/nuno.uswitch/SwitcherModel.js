.pragma library

// Pure window-list logic for the switcher, kept apart from QML so it can be
// tested with plain node (see omarchy/test-model.js).

var MINIMIZED_WORKSPACE = "special:minimized"
var MINIMIZED_TAG = /^omarchy-minimized-from-(\d+)\*?$/

// Hyprland addresses come with or without the 0x prefix depending on the
// source. Anything that isn't a hex address is refused, since it ends up
// inside a dispatched Lua expression.
function normalizeAddress(value) {
  var address = String(value || "").trim()
  if (address && address.indexOf("0x") !== 0) address = "0x" + address
  return /^0x[0-9a-f]+$/i.test(address) ? address.toLowerCase() : ""
}

// The workspace a minimized window came from, read from the tag
// omarchy-hyprland-window-minimize leaves on it; -1 when there is none.
function minimizedFrom(tags) {
  var list = tags || []
  for (var i = 0; i < list.length; i++) {
    var match = MINIMIZED_TAG.exec(String(list[i]))
    if (match) return Number(match[1])
  }
  return -1
}

// The workspace a window parked by show desktop (Super+D) came from, read from
// the desktop-hidden-from-<id> tag it carries while parked; -1 when there is none.
var DESKTOP_HIDDEN_TAG = /^desktop-hidden-from-(\d+)\*?$/

function desktopHiddenFrom(tags) {
  var list = tags || []
  for (var i = 0; i < list.length; i++) {
    var match = DESKTOP_HIDDEN_TAG.exec(String(list[i]))
    if (match) return Number(match[1])
  }
  return -1
}

// Most recent first: the addresses the plugin saw take focus, then whatever
// Hyprland's own focus history says about the rest, then the rest.
function orderByRecency(windows, mru, activeAddress) {
  var rank = {}
  for (var i = 0; i < mru.length; i++)
    if (rank[mru[i]] === undefined) rank[mru[i]] = i
  return windows.slice().sort(function(a, b) {
    if (a.address === activeAddress) return -1
    if (b.address === activeAddress) return 1
    var ra = rank[a.address], rb = rank[b.address]
    if (ra !== undefined && rb !== undefined) return ra - rb
    if (ra !== undefined) return -1
    if (rb !== undefined) return 1
    var ha = a.focusHistoryId >= 0 ? a.focusHistoryId : Infinity
    var hb = b.focusHistoryId >= 0 ? b.focusHistoryId : Infinity
    if (ha !== hb) return ha - hb
    return a.address < b.address ? -1 : (a.address > b.address ? 1 : 0)
  })
}

// windows: [{ address, workspaceId, workspaceName, monitor, minimized,
//             minimizedFrom, focusHistoryId, ... }]
// opts: { overview, workspaceId, monitor, workspaces: [{ id, name }],
//         mru, activeAddress, showMinimized }
// Returns [{ workspaceId, name, current, active: [...], minimized: [...] }].
function buildSections(windows, opts) {
  var ordered = orderByRecency(windows, opts.mru || [], opts.activeAddress || "")
  var showMinimized = opts.showMinimized !== false
  var byId = {}
  var sections = []

  function section(id, name) {
    if (!byId[id]) {
      byId[id] = { workspaceId: id, name: name || String(id), current: id === opts.workspaceId, active: [], minimized: [] }
      sections.push(byId[id])
    }
    return byId[id]
  }

  if (!opts.overview) {
    var only = section(opts.workspaceId, "")
    for (var i = 0; i < ordered.length; i++) {
      var w = ordered[i]
      if (w.minimized) {
        if (showMinimized && w.minimizedFrom === opts.workspaceId) only.minimized.push(w)
      } else if (w.workspaceId === opts.workspaceId) {
        only.active.push(w)
      }
    }
    return sections
  }

  // Every regular workspace on this monitor, empty ones too, in order.
  var known = opts.workspaces || []
  for (var k = 0; k < known.length; k++)
    if (known[k].id > 0) section(known[k].id, known[k].name)
  section(opts.workspaceId, "")

  for (var j = 0; j < ordered.length; j++) {
    var win = ordered[j]
    if (win.minimized) {
      if (showMinimized && byId[win.minimizedFrom]) byId[win.minimizedFrom].minimized.push(win)
    } else if (win.workspaceId > 0 && (win.monitor === opts.monitor || byId[win.workspaceId])) {
      section(win.workspaceId, win.workspaceName).active.push(win)
    }
  }

  sections.sort(function(a, b) { return a.workspaceId - b.workspaceId })
  return sections
}

// Visual order: each section's tiles, then its minimized strip.
function flatten(sections) {
  var out = []
  for (var s = 0; s < sections.length; s++) {
    var sec = sections[s]
    for (var a = 0; a < sec.active.length; a++) out.push({ window: sec.active[a], section: s, minimized: false })
    for (var m = 0; m < sec.minimized.length; m++) out.push({ window: sec.minimized[m], section: s, minimized: true })
  }
  return out
}

function indexOfAddress(entries, address) {
  for (var i = 0; i < entries.length; i++)
    if (entries[i].window.address === address) return i
  return -1
}

// The previous window of the current workspace, as a quick flick expects;
// the only one when it stands alone; otherwise the first window there is.
function initialAddress(sections) {
  for (var s = 0; s < sections.length; s++) {
    if (!sections[s].current) continue
    var active = sections[s].active
    if (active.length > 1) return active[1].address
    if (active.length === 1) return active[0].address
  }
  var entries = flatten(sections)
  for (var i = 0; i < entries.length; i++)
    if (!entries[i].minimized) return entries[i].window.address
  return entries.length ? entries[0].window.address : ""
}

// Step through the visual order, wrapping. Tab passes over minimized windows;
// arrow keys land on them too.
function step(entries, address, delta, includeMinimized) {
  var count = entries.length
  if (count === 0) return ""
  var index = indexOfAddress(entries, address)
  if (index < 0) index = delta > 0 ? -1 : count
  for (var n = 0; n < count; n++) {
    index = (index + delta + count) % count
    if (includeMinimized || !entries[index].minimized) return entries[index].window.address
  }
  return address
}

// The Nth (1-based) active tile of the current workspace.
function nthCurrent(sections, n) {
  for (var s = 0; s < sections.length; s++) {
    if (!sections[s].current) continue
    var w = sections[s].active[n - 1]
    return w ? w.address : ""
  }
  return ""
}

// How many items of a width fit in the available width, at least one.
function perRow(available, size, gap) {
  return Math.max(1, Math.floor((available + gap) / (size + gap)))
}

function span(count, size, gap) {
  return count > 0 ? count * size + (count - 1) * gap : 0
}

// Where item index of count goes in rows of at most per items, each row
// centered in width. Right-to-left languages fill a row from the right.
function gridPosition(index, count, per, size, height, gap, width, rightToLeft) {
  var row = Math.floor(index / per)
  var inRow = Math.min(per, count - row * per)
  var column = index - row * per
  if (rightToLeft) column = inRow - 1 - column
  return {
    x: Math.round((width - span(inRow, size, gap)) / 2) + column * (size + gap),
    y: row * (height + gap)
  }
}

// Place the sections under each other. m holds the measurements:
// { overview, maxWidth, slotWidth(scale), slotHeight(scale), otherScale, tileGap,
//   minimizedSize, minimizedGap, minimizedTop, inset, headerHeight, emptyHeight,
//   spacing }
// Each item's bodyY is where its tiles start in the whole column, below the
// name; bodyHeight is what the plain switcher shows of that section.
function layoutSections(sections, m) {
  var inset = m.overview ? m.inset : 0
  var available = m.maxWidth - inset * 2
  var out = { width: m.slotWidth(1), height: 0, byId: {}, current: null }
  var y = 0
  for (var i = 0; i < sections.length; i++) {
    var s = sections[i]
    var scale = m.overview && !s.current ? m.otherScale : 1
    var slotW = m.slotWidth(scale), slotH = m.slotHeight(scale)
    var per = perRow(available, slotW, m.tileGap)
    var miniPer = perRow(available, m.minimizedSize, m.minimizedGap)
    var tilesHeight = span(Math.ceil(s.active.length / per), slotH, m.tileGap)
    var miniHeight = span(Math.ceil(s.minimized.length / miniPer), m.minimizedSize, m.minimizedGap)
    var miniY = tilesHeight > 0 && miniHeight > 0 ? tilesHeight + m.minimizedTop : tilesHeight
    var bodyHeight = miniY + miniHeight
    if (bodyHeight === 0 && m.overview) bodyHeight = m.emptyHeight
    var bodyOffset = inset + (m.overview ? m.headerHeight : 0)
    if (i > 0) y += m.spacing
    var item = {
      y: y, height: bodyOffset + bodyHeight + inset, scale: scale,
      bodyOffset: bodyOffset, bodyY: y + bodyOffset, bodyHeight: bodyHeight,
      minimizedY: miniY, perRow: per, minimizedPerRow: miniPer
    }
    out.byId[s.workspaceId] = item
    if (s.current) out.current = item
    out.width = Math.max(out.width,
      span(Math.min(s.active.length, per), slotW, m.tileGap) + inset * 2,
      span(Math.min(s.minimized.length, miniPer), m.minimizedSize, m.minimizedGap) + inset * 2)
    y += item.height
  }
  out.width = Math.min(out.width, m.maxWidth)
  out.height = y
  return out
}

function clamp(value, low, high) {
  return Math.max(low, Math.min(high, value))
}

// Place a panel of the column's height on the screen so the current section's
// tiles sit exactly where the plain switcher, centered, draws them. The panel
// stays inside the margin; what does not fit scrolls, by scrollY to begin with.
function placePanel(layout, screenHeight, margin, padding) {
  var viewHeight = Math.min(layout.height, screenHeight - margin * 2 - padding * 2)
  var height = viewHeight + padding * 2
  if (!layout.current) return { y: Math.round((screenHeight - height) / 2), height: height, scrollY: 0 }
  var bodyY = Math.round((screenHeight - layout.current.bodyHeight) / 2)
  var y = clamp(bodyY - padding - layout.current.bodyY, margin, screenHeight - margin - height)
  var scrollY = clamp(layout.current.bodyY + y + padding - bodyY, 0, layout.height - viewHeight)
  return { y: Math.round(y), height: height, scrollY: Math.round(scrollY) }
}

// Push an address to the front of the recency list, bounded.
function touch(mru, address, limit) {
  if (!address) return mru
  var out = [address]
  for (var i = 0; i < mru.length && out.length < (limit || 200); i++)
    if (mru[i] !== address) out.push(mru[i])
  return out
}

// Keep window text to one bounded line before it reaches a Text item.
function displayTitle(title, fallback) {
  var text = String(title || "").replace(/[\u0000-\u001f\u007f]+/g, " ").trim()
  if (text.length > 300) text = text.slice(0, 300)
  return text || fallback || ""
}

if (typeof module !== "undefined") {
  module.exports = {
    normalizeAddress: normalizeAddress, minimizedFrom: minimizedFrom, desktopHiddenFrom: desktopHiddenFrom,
    orderByRecency: orderByRecency,
    buildSections: buildSections, flatten: flatten, indexOfAddress: indexOfAddress,
    initialAddress: initialAddress, step: step, perRow: perRow, gridPosition: gridPosition,
    layoutSections: layoutSections, placePanel: placePanel, nthCurrent: nthCurrent, touch: touch,
    displayTitle: displayTitle, MINIMIZED_WORKSPACE: MINIMIZED_WORKSPACE
  }
}
