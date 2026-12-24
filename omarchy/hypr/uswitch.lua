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

local function open(name)
  return function()
    hl.dispatch(hl.dsp.submap("uswitch"))
    hl.dispatch(shortcut(name))
  end
end

local function leave(name)
  return function()
    hl.dispatch(shortcut(name))
    hl.dispatch(hl.dsp.submap("reset"))
  end
end

-- The panel is frosted glass, as on macOS: blur what is behind it, but not
-- the clear desktop around it. It appears at once, like Omarchy's overlays.
hl.layer_rule({ match = { namespace = "^omarchy-uswitch$" }, blur = true, ignore_alpha = 0.2, no_anim = true, animation = "none" })

local tab = hold .. " + TAB"
local back = hold .. " + SHIFT + TAB"

o.rebind(tab, "uSwitch: switch windows", open("next"))
o.rebind(back, "uSwitch: switch windows (backwards)", open("prev"))
if overview_key then
  o.rebind(hold .. " + " .. overview_key, "uSwitch: all-workspaces overview", open("overviewNext"))
  o.rebind(hold .. " + SHIFT + " .. overview_key, "uSwitch: all-workspaces overview (backwards)", open("overviewPrev"))
end

hl.define_submap("uswitch", function()
  hl.bind(tab, shortcut("next"), { description = "uSwitch: next window", repeating = true })
  hl.bind(back, shortcut("prev"), { description = "uSwitch: previous window", repeating = true })
  if overview_key then
    hl.bind(hold .. " + " .. overview_key, shortcut("overviewNext"), { description = "uSwitch: next window (overview)" })
    hl.bind(hold .. " + SHIFT + " .. overview_key, shortcut("overviewPrev"), { description = "uSwitch: previous window (overview)" })
  end
  -- Letting go of the hold key commits, whatever else is still held.
  hl.bind(hold_key, leave("commit"), {
    description = "uSwitch: raise the selected window",
    release = true, ignore_mods = true, transparent = true, non_consuming = true,
  })
  hl.bind("Escape", leave("cancel"), { description = "uSwitch: cancel", ignore_mods = true })
end)

