-- uSwitch: window switcher with window thumbnails, for Omarchy.
--
-- The switcher itself is the Omarchy shell plugin nuno.uswitch. These binds
-- reach it through Hyprland global shortcuts (hyprctl globalshortcuts lists
-- them), so a keypress spawns nothing.
--
-- Load it from ~/.config/hypr/bindings.lua, after any binding of the same keys:
--   require("hypr.uswitch")
--
-- Super+Tab opens the switcher and enters the "uswitch" submap. In there only
-- these binds run, so Super+W, Super+Q and Super+M reach the switcher (close,
-- quit, minimize the selected window) instead of acting on the focused one.
-- Releasing Super raises the selection and leaves the submap; so does Escape,
-- without switching. A keypress the submap does not bind goes to the switcher.

-- To change the keys, set these before the require:
--   uswitch_hold = "ALT"; uswitch_hold_key = "Alt_L"   -- hold Alt instead
--   uswitch_overview_key = "grave"                       -- an overview chord
local hold = _G.uswitch_hold or "SUPER"
local hold_key = _G.uswitch_hold_key or "Super_L"
local overview_key = _G.uswitch_overview_key

local function shortcut(name)
  return hl.dsp.global("uswitch:" .. name)
end

-- Two binds on the one chord. Hyprland runs a bind that sends a global shortcut
-- again when its key comes up, so entering the submap from that bind would
-- enter it once more after a Super released before Tab had already left it.
local function open(keys, description, name)
  o.rebind(keys, description, shortcut(name))
  hl.bind(keys, hl.dsp.submap("uswitch"))
end

local function leave(name)
  return function()
    if hl.get_current_submap() ~= "uswitch" then return end
    hl.dispatch(shortcut(name))
    hl.dispatch(hl.dsp.submap("reset"))
  end
end

-- The panel is frosted glass, as on macOS: blur what is behind it, but not
-- the clear desktop around it. It appears at once, like Omarchy's overlays.
hl.layer_rule({ match = { namespace = "^omarchy-uswitch$" }, blur = true, ignore_alpha = 0.2, no_anim = true, animation = "none" })

local tab = hold .. " + TAB"
local back = hold .. " + SHIFT + TAB"

open(tab, "uSwitch: switch windows", "next")
open(back, "uSwitch: switch windows (backwards)", "prev")
if overview_key then
  open(hold .. " + " .. overview_key, "uSwitch: all-workspaces overview", "overviewNext")
  open(hold .. " + SHIFT + " .. overview_key, "uSwitch: all-workspaces overview (backwards)", "overviewPrev")
end

hl.define_submap("uswitch", function()
  hl.bind(tab, shortcut("next"), { description = "uSwitch: next window", repeating = true })
  hl.bind(back, shortcut("prev"), { description = "uSwitch: previous window", repeating = true })
  if overview_key then
    hl.bind(hold .. " + " .. overview_key, shortcut("overviewNext"), { description = "uSwitch: next window (overview)" })
    hl.bind(hold .. " + SHIFT + " .. overview_key, shortcut("overviewPrev"), { description = "uSwitch: previous window (overview)" })
  end
  hl.bind("Escape", leave("cancel"), { description = "uSwitch: cancel", ignore_mods = true })
end)

-- Letting go of the hold key commits, whatever else is still held. Hyprland
-- matches a release against the submap its press was in, which is the one from
-- before the switcher opened, so these binds are in every submap and leave()
-- checks for ours. They go by key code because a bind on a modifier's name does
-- not run while another key, such as Tab, is down: left and right Super, and
-- left Alt, which is Super on a keyboard with the two swapped in its kb_options.
for _, key in ipairs({ "code:133", "code:134", "code:64", hold_key }) do
  hl.bind(key, leave("commit"), {
    description = "uSwitch: raise the selected window",
    release = true, ignore_mods = true, transparent = true, non_consuming = true, submap_universal = true,
  })
end
