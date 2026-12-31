import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "SwitcherModel.js" as Model

// uSwitch for Omarchy: a window switcher with a thumbnail per window.
//
// Hyprland drives it through global shortcuts (see omarchy/hypr/uswitch.lua):
// the hold chord (Super+Tab) opens it and steps, and releasing the hold key
// raises the selection. While it is open Hyprland sits in the "uswitch" submap,
// so only the switcher's own keys reach the compositor; everything else lands
// here, on an overlay with exclusive keyboard focus.
Item {
  id: root

  property var shell: null
  property var manifest: null

  // ---------------------------------------------------------------- settings
  // How long a held chord waits before the overlay appears. A quicker flick
  // switches without flashing it. 0 shows it at once, as uSwitch's default.
  property int flickDelay: 0
  property bool showMinimized: true
  // Non-current workspaces render this much smaller in the overview.
  property real otherWorkspaceScale: 0.72
  // The macOS app's sizes are in points, and a Mac packs about 110 of those
  // into an inch. A 27" 1080p monitor has 80 pixels to the inch, so the same
  // numbers come out a third larger there. 1 gives the macOS numbers.
  property real sizeScale: 0.75

  // ------------------------------------------------------------------ state
  property bool opened: false
  property bool revealed: false
  property bool overview: false
  // Opened by a held chord: releasing the hold key commits.
  property bool holding: false
  property string selectedAddress: ""
  // Most recently focused windows, newest first, as seen while the shell runs.
  property var mru: []
  // Workspace and monitor the switcher opened on, fixed while it is open.
  property int openWorkspaceId: -1
  property string openMonitor: ""

  readonly property string pluginId: (root.manifest && root.manifest.id) || "nuno.uswitch"

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ------------------------------------------------------------ appearance
  // HyperSwitch's look, in the macOS app's measurements (points): a frosted
  // rounded panel over the undimmed desktop, a big app icon on each thumbnail,
  // a soft white box around the selected tile and its title.
  readonly property color panelColor: Qt.rgba(0.16, 0.17, 0.23, 0.74)
  readonly property color panelEdge: Qt.rgba(1, 1, 1, 0.10)
  readonly property color textColor: "white"
  readonly property color accent: Commons.Color.accent
  readonly property int panelRadius: sized(16)
  readonly property int panelPadding: sized(20)
  readonly property int tileWidth: sized(180)
  readonly property int thumbHeight: Math.round(tileWidth * 2 / 3)
  readonly property int iconSize: Math.round(tileWidth * 0.31)
  // The selection box reaches this far around a tile and its title.
  readonly property int tilePadding: sized(10)
  readonly property int tileGap: sized(4)
  readonly property int titleGap: sized(5)
  // Text shrinks less than the rest, to stay readable.
  readonly property int titleSize: Math.max(Style.space(11), sized(13))
  readonly property int smallTextSize: Math.max(Style.space(9), sized(10))
  readonly property int minimizedSize: sized(30)
  readonly property int minimizedGap: sized(8)
  readonly property real minimizedIdleOpacity: 0.4
  readonly property int sectionPadding: sized(10)
  readonly property int sectionSpacing: sized(8)
  // A plain sans, as macOS uses its system font here, not the theme's monospace.
  readonly property string fontFamily: Qt.fontFamilies().indexOf("Inter") >= 0 ? "Inter" : "Noto Sans"
  property string hoveredAddress: ""

  function sized(px) { return Style.space(px * root.sizeScale) }

  // ------------------------------------------------------------- the model
  function snapshotWindows() {
    var out = []
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      var t = toplevels[i]
      var wl = t.wayland
      if (!wl) continue
      var ipc = t.lastIpcObject || {}
      var workspace = t.workspace
      var workspaceName = workspace ? String(workspace.name) : ""
      var minimized = workspaceName === Model.MINIMIZED_WORKSPACE
      // A window parked by show desktop still belongs to its workspace: it is
      // listed there, and picking it brings that workspace's windows back.
      var hiddenFrom = !minimized && workspace && workspace.id < 0 ? Model.desktopHiddenFrom(ipc.tags) : -1
      var desktopHidden = hiddenFrom >= 1
      // A dialog goes with its parent, unless it is minimized on its own.
      if (wl.parent && !minimized) continue
      // Scratchpads and other special workspaces are not places to switch to.
      if (!minimized && !desktopHidden && workspace && workspace.id < 0) continue
      var address = Model.normalizeAddress(t.address)
      if (!address) continue
      out.push({
        address: address,
        appId: String(wl.appId || ipc.class || ""),
        title: Model.displayTitle(t.title || wl.title, String(wl.appId || "")),
        workspaceId: desktopHidden ? hiddenFrom : (workspace ? workspace.id : -1),
        workspaceName: desktopHidden ? String(hiddenFrom) : workspaceName,
        desktopHidden: desktopHidden,
        desktopHiddenFrom: hiddenFrom,
        monitor: t.monitor ? String(t.monitor.name) : "",
        minimized: minimized,
        minimizedFrom: minimized ? Model.minimizedFrom(ipc.tags) : -1,
        focusHistoryId: typeof ipc.focusHistoryID === "number" ? ipc.focusHistoryID : -1,
        toplevel: wl
      })
    }
    return out
  }

  function monitorWorkspaces() {
    var out = []
    var values = Hyprland.workspaces.values
    for (var i = 0; i < values.length; i++) {
      var w = values[i]
      if (w.id > 0 && w.monitor && String(w.monitor.name) === root.openMonitor)
        out.push({ id: w.id, name: String(w.name) })
    }
    return out
  }

  readonly property var sections: {
    if (!root.opened) return []
    return Model.buildSections(root.snapshotWindows(), {
      overview: root.overview,
      workspaceId: root.openWorkspaceId,
      monitor: root.openMonitor,
      workspaces: root.overview ? root.monitorWorkspaces() : [],
      mru: root.mru,
      activeAddress: Hyprland.activeToplevel ? Model.normalizeAddress(Hyprland.activeToplevel.address) : "",
      showMinimized: root.showMinimized
    })
  }
  readonly property var entries: Model.flatten(root.sections)
  readonly property int windowCount: root.entries.length

  // The views are keyed by workspace id and window address and look the rest up
  // here, so a tile and its thumbnail survive every change of the list.
  readonly property var sectionsById: {
    var out = {}
    for (var i = 0; i < root.sections.length; i++) out[root.sections[i].workspaceId] = root.sections[i]
    return out
  }
  readonly property var windowsByAddress: {
    var out = {}
    for (var i = 0; i < root.entries.length; i++) out[root.entries[i].window.address] = root.entries[i].window
    return out
  }
  readonly property var noSection: ({ workspaceId: -1, name: "", current: false, active: [], minimized: [] })
  readonly property var noWindow: ({ address: "", appId: "", title: "", toplevel: null })
  function addresses(windows) { return windows.map(function(w) { return w.address }) }

  // A closed or vanished window hands the selection to its neighbour.
  onEntriesChanged: {
    if (!root.opened) return
    if (root.windowCount === 0) {
      if (root.revealed) root.dismiss()
      return
    }
    if (Model.indexOfAddress(root.entries, root.selectedAddress) < 0)
      root.selectedAddress = Model.initialAddress(root.sections)
  }

  function selectedEntry() {
    var i = Model.indexOfAddress(root.entries, root.selectedAddress)
    return i >= 0 ? root.entries[i] : null
  }

  // ------------------------------------------------------------ open/close
  function begin(overview, holding) {
    var monitor = Hyprland.focusedMonitor
    root.openMonitor = monitor ? String(monitor.name) : ""
    root.openWorkspaceId = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
    morphAnimation.stop()
    root.morph = 1
    root.overview = overview
    root.holding = holding
    root.opened = true
    root.selectedAddress = Model.initialAddress(root.sections)
    // Tags and focus history arrive with the next answer; the list follows.
    Hyprland.refreshToplevels()
    Hyprland.refreshWorkspaces()
    root.hoveredAddress = ""
    pointerGate.reset()
    if (root.flickDelay > 0 && holding) revealTimer.restart()
    else root.reveal()
  }

  function reveal() {
    revealTimer.stop()
    if (!root.opened) return
    if (root.windowCount === 0) {
      root.dismiss()
      return
    }
    root.revealed = true
    scroller.contentY = root.placement.scrollY
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  // The shell's summon (omarchy-shell shell toggle nuno.uswitch): no held key,
  // so Enter or a click picks the window.
  function open(payloadJson) {
    var payload = {}
    try { payload = JSON.parse(payloadJson || "{}") || {} } catch (e) { payload = {} }
    if (root.opened) return
    root.begin(payload.overview === true, false)
  }

  function close() {
    revealTimer.stop()
    root.opened = false
    root.revealed = false
    root.holding = false
    leaveSubmap()
  }

  function dismiss() {
    root.close()
    if (root.shell && typeof root.shell.hide === "function") root.shell.hide(root.pluginId)
  }

  function toggle() {
    if (root.opened) root.dismiss()
    else root.open("{}")
  }

  function leaveSubmap() {
    Hyprland.dispatch("hl.dsp.submap(\"reset\")")
  }

  // A held chord: open on the first press, step on the next ones.
  function chord(delta, overview) {
    if (!root.opened) {
      root.begin(overview, true)
      // Backwards from the start lands on the last window, as Cmd+Shift+Tab does.
      if (delta < 0 && root.entries.length > 0)
        root.selectedAddress = Model.step(root.entries, root.entries[0].window.address, -1, false)
      if (root.windowCount === 0) root.dismiss()
      return
    }
    if (overview !== root.overview && !root.overview) root.setOverview(true)
    root.move(delta, false)
  }

  // Releasing the hold key. Before the overlay showed (a flick), this still
  // switches to the selection.
  function release() {
    if (!root.opened || !root.holding) return
    root.commit()
  }

  // ------------------------------------------------------------- selection
  function move(delta, includeMinimized) {
    pointerGate.reset()
    root.selectedAddress = Model.step(root.entries, root.selectedAddress, delta, includeMinimized)
  }

  function setOverview(on) {
    var keep = root.selectedAddress
    root.morphFrom = { x: card.x, y: card.y, width: card.width, height: card.height, bodyY: root.bodyScreenY() }
    morphAnimation.stop()
    root.morph = 0
    root.overview = on
    if (on) Hyprland.refreshWorkspaces()
    pointerGate.reset()
    root.selectedAddress = Model.indexOfAddress(root.entries, keep) >= 0 ? keep : Model.initialAddress(root.sections)
    scroller.contentY = root.placement.scrollY
    root.morphShift = 0
    root.morphShift = root.morphFrom.bodyY - root.bodyScreenY()
    morphAnimation.duration = Style.duration(on ? 200 : 140)
    morphAnimation.restart()
  }

  function commit() {
    var entry = root.selectedEntry()
    var workspace = root.openWorkspaceId
    root.dismiss()
    if (entry) root.activate(entry.window, workspace)
  }

  function target(address) {
    return "window = \"address:" + address + "\""
  }

  // A minimized window first comes back to the workspace the switcher opened
  // on, the way the dock brings one back; then it is focused and raised.
  // Focusing a window on another workspace goes to that workspace.
  function activate(win, workspace) {
    var address = Model.normalizeAddress(win.address)
    if (!address) {
      win.toplevel.activate()
      return
    }
    if (win.minimized && workspace >= 1)
      Hyprland.dispatch("hl.dsp.window.move({ workspace = \"" + workspace + "\", follow = false, " + target(address) + " })")
    if (win.desktopHidden)
      root.restoreDesktop(win.desktopHiddenFrom)
    Hyprland.dispatch("hl.dsp.focus({ " + target(address) + " })")
    Hyprland.dispatch("hl.dsp.window.alter_zorder({ mode = \"top\", " + target(address) + " })")
  }

  // Undo show desktop on one workspace, as pressing Super+D again would: every
  // window parked from it goes back and loses its tags. Each is moved by
  // address rather than focused, since focusing a window on special:hidden
  // opens that workspace over the restored ones.
  function restoreDesktop(origin) {
    if (!(origin >= 1)) return
    var all = root.snapshotWindows()
    for (var i = 0; i < all.length; i++) {
      var w = all[i]
      if (!w.desktopHidden || w.desktopHiddenFrom !== origin) continue
      var address = Model.normalizeAddress(w.address)
      if (!address) continue
      Hyprland.dispatch("hl.dsp.window.move({ workspace = \"" + origin + "\", follow = false, " + target(address) + " })")
      Hyprland.dispatch("hl.dsp.window.tag({ tag = \"-desktop-hidden-from-" + origin + "\", " + target(address) + " })")
      Hyprland.dispatch("hl.dsp.window.tag({ tag = \"-desktop-hidden-focused\", " + target(address) + " })")
    }
  }

  // --------------------------------------------------- actions while open
  function closeSelected() {
    var entry = root.selectedEntry()
    if (!entry) return
    root.selectedAddress = Model.step(root.entries, entry.window.address, 1, true)
    entry.window.toplevel.close()
  }

  // Quit: close every window of the selected app.
  function quitSelected() {
    var entry = root.selectedEntry()
    if (!entry || !entry.window.appId) return
    var appId = entry.window.appId
    var all = root.snapshotWindows()
    for (var i = 0; i < all.length; i++)
      if (all[i].appId === appId) all[i].toplevel.close()
  }

  function toggleMinimizeSelected() {
    var entry = root.selectedEntry()
    if (!entry) return
    var address = Model.normalizeAddress(entry.window.address)
    if (!address) return
    if (entry.window.minimized) {
      var back = entry.window.minimizedFrom >= 1 ? entry.window.minimizedFrom : root.openWorkspaceId
      if (back >= 1)
        Hyprland.dispatch("hl.dsp.window.move({ workspace = \"" + back + "\", follow = false, " + target(address) + " })")
    } else {
      Quickshell.execDetached(["omarchy-hyprland-window-minimize", address])
    }
    Hyprland.refreshToplevels()
  }

  function jumpTo(n) {
    var address = Model.nthCurrent(root.sections, n)
    if (!address) return
    root.selectedAddress = address
    root.commit()
  }

  // ------------------------------------------------------------ recency
  Connections {
    target: Hyprland
    function onActiveToplevelChanged() {
      var t = Hyprland.activeToplevel
      if (!t) return
      root.mru = Model.touch(root.mru, Model.normalizeAddress(t.address), 200)
    }
  }

  Component.onCompleted: {
    Hyprland.refreshToplevels()
    if (Hyprland.activeToplevel)
      root.mru = Model.touch(root.mru, Model.normalizeAddress(Hyprland.activeToplevel.address), 200)
  }

  Component.onDestruction: if (root.opened) leaveSubmap()

  Timer {
    id: revealTimer
    interval: Math.max(1, root.flickDelay)
    repeat: false
    onTriggered: root.reveal()
  }

  // ------------------------------------------------------- global shortcuts
  GlobalShortcut {
    appid: "uswitch"
    name: "next"
    description: "uSwitch: open the switcher, or select the next window"
    onPressed: root.chord(1, false)
  }
  GlobalShortcut {
    appid: "uswitch"
    name: "prev"
    description: "uSwitch: open the switcher, or select the previous window"
    onPressed: root.chord(-1, false)
  }
  GlobalShortcut {
    appid: "uswitch"
    name: "overviewNext"
    description: "uSwitch: open the all-workspaces overview, or select the next window"
    onPressed: root.chord(1, true)
  }
  GlobalShortcut {
    appid: "uswitch"
    name: "overviewPrev"
    description: "uSwitch: open the all-workspaces overview, or select the previous window"
    onPressed: root.chord(-1, true)
  }
  GlobalShortcut {
    appid: "uswitch"
    name: "commit"
    description: "uSwitch: raise the selected window (hold key released)"
    onPressed: root.release()
    // Bound to a key release, which Hyprland passes on as one.
    onReleased: root.release()
  }
  GlobalShortcut {
    appid: "uswitch"
    name: "cancel"
    description: "uSwitch: close without switching"
    onPressed: if (root.opened) root.dismiss()
  }

  ShellIpc {
    target: "nuno.uswitch"

    function next(): void { root.chord(1, false) }
    function prev(): void { root.chord(-1, false) }
    function overview(): void { root.chord(1, true) }
    function commit(): void { root.release() }
    function cancel(): void { if (root.opened) root.dismiss() }
    function toggle(): void { root.toggle() }
    // What the switcher would list right now, without opening it.
    function dump(overview: string): string { return root.dump(overview === "true") }
  }

  function dump(overview) {
    var monitor = Hyprland.focusedMonitor
    var name = monitor ? String(monitor.name) : ""
    var saved = root.openMonitor
    root.openMonitor = name
    var sections = Model.buildSections(root.snapshotWindows(), {
      overview: overview,
      workspaceId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1,
      monitor: name,
      workspaces: overview ? root.monitorWorkspaces() : [],
      mru: root.mru,
      activeAddress: Hyprland.activeToplevel ? Model.normalizeAddress(Hyprland.activeToplevel.address) : "",
      showMinimized: root.showMinimized
    })
    root.openMonitor = saved
    return JSON.stringify(sections.map(function(s) {
      return { workspace: s.workspaceId, current: s.current,
        active: s.active.map(function(w) { return w.appId + " " + w.address }),
        minimized: s.minimized.map(function(w) { return w.appId + " " + w.address }) }
    }), null, 1)
  }

  PointerMoveGate {
    id: pointerGate
    referenceItem: backdrop
  }


  // ------------------------------------------------------------------ view
  function slotWidth(scale) { return Math.round(root.tileWidth * scale) + root.tilePadding * 2 }
  function titleSizeAt(scale) { return Math.max(Style.space(9), Math.round(root.titleSize * scale)) }
  function titleHeight(scale) { return Math.ceil(root.titleSizeAt(scale) * 1.4) }
  function slotHeight(scale) {
    return root.tilePadding * 2 + Math.round(root.thumbHeight * scale) + root.titleGap + root.titleHeight(scale)
  }

  readonly property int screenMarginX: Style.space(80)
  readonly property int screenMarginY: Style.space(60)
  readonly property var layout: Model.layoutSections(root.sections, {
    overview: root.overview,
    maxWidth: panel.width - root.screenMarginX * 2 - root.panelPadding * 2,
    slotWidth: root.slotWidth, slotHeight: root.slotHeight,
    otherScale: root.otherWorkspaceScale, tileGap: root.tileGap,
    minimizedSize: root.minimizedSize, minimizedGap: root.minimizedGap, minimizedTop: root.sized(16),
    inset: root.sectionPadding, headerHeight: Math.ceil(root.smallTextSize * 1.4) + root.sized(6),
    emptyHeight: Math.ceil(root.smallTextSize * 1.4), spacing: root.sectionSpacing
  })
  readonly property var placement: Model.placePanel(root.layout, panel.height, root.screenMarginY, root.panelPadding)
  readonly property int panelWidth: root.layout.width + root.panelPadding * 2

  // Showing or hiding the other workspaces: the panel grows from the frame it
  // had to its new one while they fade in, and the current workspace's tiles
  // hold still. morph runs from 0 to 1 over that and rests at 1.
  property real morph: 1
  property var morphFrom: ({ x: 0, y: 0, width: 0, height: 0, bodyY: 0 })
  // How far the tiles would jump where the screen edge keeps them from
  // holding still; they glide over that distance instead.
  property real morphShift: 0
  function morphed(from, to) { return from + (to - from) * root.morph }
  function bodyScreenY() {
    var body = root.layout.current ? root.layout.current.bodyY : 0
    return root.placement.y + root.panelPadding + body - scroller.contentY + root.morphShift * (1 - root.morph)
  }

  NumberAnimation {
    id: morphAnimation
    target: root
    property: "morph"
    to: 1
    easing.type: Easing.OutCubic
    onFinished: root.morphShift = 0
  }

  OverlayWindow {
    id: panel
    shown: root.opened && root.revealed
    WlrLayershell.namespace: "omarchy-uswitch"
    // The surface gets its size after it maps.
    onHeightChanged: if (root.revealed) scroller.contentY = root.placement.scrollY

    // The desktop stays as it is around the panel; a click there cancels.
    MouseArea {
      id: backdrop
      anchors.fill: parent
      onClicked: root.dismiss()
    }

    Rectangle {
      id: card
      readonly property real finalX: Math.round((panel.width - root.panelWidth) / 2)

      x: root.morphed(root.morphFrom.x, finalX)
      y: root.morphed(root.morphFrom.y, root.placement.y)
      width: root.morphed(root.morphFrom.width, root.panelWidth)
      height: root.morphed(root.morphFrom.height, root.placement.height)
      radius: root.panelRadius
      color: root.panelColor
      border.width: 1
      border.color: root.panelEdge

      MouseArea { anchors.fill: parent; onClicked: {} }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function(event) {
          var key = Util.readingKey(event)
          // Close, quit and minimize want the hold key down, as Cmd+W does on
          // macOS, so a stray letter never closes anything.
          var held = (event.modifiers & (Qt.MetaModifier | Qt.AltModifier)) !== 0
          var accepted = true
          if (event.key === Qt.Key_Escape) root.dismiss()
          else if (event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) root.move(-1, false)
          else if (event.key === Qt.Key_Tab) root.move(1, false)
          else if (key === Qt.Key_Right || event.key === Qt.Key_Down) root.move(1, true)
          else if (key === Qt.Key_Left || event.key === Qt.Key_Up) root.move(-1, true)
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) root.commit()
          else if (held && event.key === Qt.Key_W) root.closeSelected()
          else if (held && event.key === Qt.Key_Q) root.quitSelected()
          else if (held && event.key === Qt.Key_M) root.toggleMinimizeSelected()
          else if (event.key === Qt.Key_S || event.key === Qt.Key_F) root.setOverview(!root.overview)
          else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) root.jumpTo(event.key - Qt.Key_0)
          else accepted = false
          event.accepted = accepted
        }
        Keys.onReleased: function(event) {
          if (event.isAutoRepeat) return
          if (event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R || event.key === Qt.Key_Meta
              || event.key === Qt.Key_Alt) {
            root.release()
            event.accepted = true
          }
        }
      }

      // Laid out for the final frame and held there, while the card's edges
      // move over it.
      Item {
        anchors.fill: parent
        clip: true

        Flickable {
          id: scroller
          x: card.finalX - card.x + root.panelPadding
          y: root.placement.y - card.y + root.panelPadding + root.morphShift * (1 - root.morph)
          width: root.layout.width
          height: root.placement.height - root.panelPadding * 2
          contentWidth: width
          contentHeight: root.layout.height
          clip: contentHeight > height
          boundsBehavior: Flickable.StopAtBounds
          interactive: contentHeight > height

          Repeater {
            model: ScriptModel { values: root.sections.map(function(s) { return s.workspaceId }) }

            delegate: Rectangle {
              id: sectionView
              required property var modelData
              readonly property var section: root.sectionsById[modelData] || root.noSection
              readonly property var place: root.layout.byId[modelData] || ({ y: 0, height: 0, scale: 1, bodyOffset: 0, minimizedY: 0, perRow: 1, minimizedPerRow: 1 })
              readonly property bool tinted: root.overview && section.current
              readonly property int inset: root.overview ? root.sectionPadding : 0

              y: place.y
              width: scroller.width
              height: place.height
              radius: root.sized(12)
              color: tinted ? Qt.alpha(root.accent, 0.06 * root.morph) : "transparent"
              border.width: tinted ? 1 : 0
              border.color: Qt.alpha(root.accent, 0.25 * root.morph)
              opacity: section.current ? 1 : root.morph

              // Overview: each workspace under its name, in small caps.
              Text {
                visible: root.overview
                x: sectionView.inset
                y: sectionView.inset
                width: parent.width - sectionView.inset * 2
                opacity: sectionView.section.current ? root.morph : 1
                textFormat: Text.PlainText
                text: strings.t("workspace").arg(sectionView.section.name).toUpperCase()
                elide: Text.ElideRight
                color: Qt.alpha(root.textColor, 0.75)
                font.family: root.fontFamily
                font.pixelSize: root.smallTextSize
                font.weight: Font.Bold
                leftPadding: Style.space(2)
              }

              Item {
                id: sectionBody
                x: sectionView.inset
                y: sectionView.place.bodyOffset
                width: parent.width - sectionView.inset * 2

                Text {
                  visible: root.overview && sectionView.section.active.length === 0 && sectionView.section.minimized.length === 0
                  width: parent.width
                  textFormat: Text.PlainText
                  text: strings.t("noWindows")
                  color: Qt.alpha(root.textColor, 0.45)
                  font.family: root.fontFamily
                  font.pixelSize: root.smallTextSize
                  leftPadding: Style.space(2)
                }

                Repeater {
                  model: ScriptModel { values: root.addresses(sectionView.section.active) }
                  delegate: WindowTile {
                    required property int index
                    readonly property var spot: Model.gridPosition(index, sectionView.section.active.length, sectionView.place.perRow,
                      width, height, root.tileGap, sectionBody.width, Commons.I18n.rightToLeft)
                    x: spot.x
                    y: spot.y
                    scaleFactor: sectionView.place.scale
                  }
                }

                Repeater {
                  model: ScriptModel { values: root.addresses(sectionView.section.minimized) }
                  delegate: MinimizedTile {
                    required property int index
                    readonly property var spot: Model.gridPosition(index, sectionView.section.minimized.length, sectionView.place.minimizedPerRow,
                      width, height, root.minimizedGap, sectionBody.width, Commons.I18n.rightToLeft)
                    x: spot.x
                    y: sectionView.place.minimizedY + spot.y
                  }
                }
              }
            }
          }
        }
      }
    }
  }

  // --------------------------------------------------------- delegates
  function iconFor(appId) {
    var entry = appId ? DesktopEntries.heuristicLookup(appId) : null
    var names = []
    if (entry && entry.icon) names.push(entry.icon)
    if (appId) names.push(appId, String(appId).toLowerCase())
    for (var i = 0; i < names.length; i++) {
      var path = Quickshell.iconPath(names[i], true)
      if (path && path.length > 0) return path
    }
    return Quickshell.iconPath("application-x-executable", true)
  }

  function ensureVisible(item) {
    if (!item || !scroller.interactive) return
    var p = item.mapToItem(scroller.contentItem, 0, 0)
    if (p.y < scroller.contentY) scroller.contentY = p.y
    else if (p.y + item.height > scroller.contentY + scroller.height)
      scroller.contentY = p.y + item.height - scroller.height
  }

  // A thumbnail with the app's icon on it and the title underneath. The
  // selected one sits in a soft white box that takes in its title.
  component WindowTile: Item {
    id: tile
    required property var modelData
    readonly property var win: root.windowsByAddress[modelData] || root.noWindow
    property real scaleFactor: 1
    readonly property bool selected: modelData === root.selectedAddress
    readonly property bool hovered: modelData === root.hoveredAddress
    readonly property int thumbWidth: Math.round(root.tileWidth * scaleFactor)
    readonly property int thumbHeight: Math.round(root.thumbHeight * scaleFactor)

    width: thumbWidth + root.tilePadding * 2
    height: root.slotHeight(scaleFactor)

    onSelectedChanged: if (selected) root.ensureVisible(tile)

    Rectangle {
      anchors.fill: parent
      radius: root.sized(10)
      color: tile.selected ? Qt.rgba(1, 1, 1, 0.18) : (tile.hovered ? Qt.rgba(1, 1, 1, 0.10) : "transparent")
    }

    Item {
      id: thumbBox
      x: root.tilePadding
      y: root.tilePadding
      width: tile.thumbWidth
      height: tile.thumbHeight

      // Until a capture lands, a dark well holds the icon.
      Rectangle {
        anchors.fill: parent
        radius: root.sized(8)
        color: Qt.rgba(0, 0, 0, 0.25)
        visible: !thumb.hasContent
      }

      // Captured once as the switcher opens. Every tile is the same size;
      // the window keeps its shape inside it.
      ScreencopyView {
        id: thumb
        anchors.centerIn: parent
        captureSource: root.revealed && !captureRetry.resetting ? tile.win.toplevel : null
        live: false
        constraintSize: Qt.size(thumbBox.width, thumbBox.height)
        readonly property real ratio: sourceSize.width > 0 && sourceSize.height > 0 ? sourceSize.width / sourceSize.height : thumbBox.width / thumbBox.height
        width: Math.min(thumbBox.width, thumbBox.height * ratio)
        height: Math.min(thumbBox.height, thumbBox.width / ratio)
        visible: hasContent
      }

      // A capture fails while its window is still changing size, as right after
      // another one closed. Ask again until it has settled.
      Timer {
        id: captureRetry
        property bool resetting: false
        property int tries: 0
        interval: 150
        repeat: true
        running: root.revealed && !thumb.hasContent && tries < 8
        onTriggered: {
          tries++
          resetting = true
          resetting = false
        }
      }
      Connections {
        target: root
        function onRevealedChanged() { captureRetry.tries = 0 }
      }

      Image {
        id: appIcon
        anchors.centerIn: parent
        width: Math.round(root.iconSize * tile.scaleFactor)
        height: width
        sourceSize: Qt.size(width * 2, height * 2)
        source: root.iconFor(tile.win.appId)
        asynchronous: true
        smooth: true
        mipmap: true
        fillMode: Image.PreserveAspectFit
        layer.enabled: true
        layer.effect: MultiEffect {
          shadowEnabled: true
          shadowColor: Qt.rgba(0, 0, 0, 0.55)
          shadowBlur: 0.5
          shadowVerticalOffset: Style.space(1)
        }
      }
    }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      y: thumbBox.y + thumbBox.height + root.titleGap
      width: tile.thumbWidth
      height: root.titleHeight(tile.scaleFactor)
      verticalAlignment: Text.AlignVCenter
      horizontalAlignment: Text.AlignHCenter
      textFormat: Text.PlainText
      text: tile.win.title || strings.t("untitled")
      elide: Text.ElideMiddle
      maximumLineCount: 1
      color: root.textColor
      font.family: root.fontFamily
      font.pixelSize: root.titleSizeAt(tile.scaleFactor)
      font.weight: Font.Bold
    }

    MouseArea {
      id: tileMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onPositionChanged: function(mouse) {
        if (pointerGate.moved(tileMouse, mouse)) root.hoveredAddress = tile.modelData
      }
      onExited: if (root.hoveredAddress === tile.modelData) root.hoveredAddress = ""
      onClicked: {
        root.selectedAddress = tile.modelData
        root.commit()
      }
    }
  }

  // A minimized window is its app's icon alone, faded until it is the target.
  component MinimizedTile: Rectangle {
    id: mini
    required property var modelData
    readonly property var win: root.windowsByAddress[modelData] || root.noWindow
    readonly property bool selected: modelData === root.selectedAddress
    readonly property bool hovered: modelData === root.hoveredAddress

    width: root.minimizedSize
    height: root.minimizedSize
    radius: root.sized(7)
    color: selected ? Qt.rgba(1, 1, 1, 0.18) : (hovered ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.06))
    border.width: selected ? 2 : 1
    border.color: selected ? root.accent : (hovered ? Qt.rgba(1, 1, 1, 0.5) : Qt.rgba(1, 1, 1, 0.12))

    onSelectedChanged: if (selected) root.ensureVisible(mini)

    Image {
      anchors.centerIn: parent
      width: root.minimizedSize - root.sized(10)
      height: width
      sourceSize: Qt.size(width * 2, height * 2)
      source: root.iconFor(mini.win.appId)
      asynchronous: true
      fillMode: Image.PreserveAspectFit
      opacity: mini.selected || mini.hovered ? 1 : root.minimizedIdleOpacity
    }

    MouseArea {
      id: miniMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onPositionChanged: function(mouse) {
        if (pointerGate.moved(miniMouse, mouse)) root.hoveredAddress = mini.modelData
      }
      onExited: if (root.hoveredAddress === mini.modelData) root.hoveredAddress = ""
      onClicked: {
        root.selectedAddress = mini.modelData
        root.commit()
      }
    }
  }
}
