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

// Split a list into rows of at most size items.
function chunk(list, size) {
  var n = Math.max(1, Math.floor(size) || 1)
  var out = []
  for (var i = 0; i < list.length; i += n) out.push(list.slice(i, i + n))
  return out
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
    initialAddress: initialAddress, step: step, chunk: chunk, nthCurrent: nthCurrent, touch: touch,
    displayTitle: displayTitle, MINIMIZED_WORKSPACE: MINIMIZED_WORKSPACE
  }
}
