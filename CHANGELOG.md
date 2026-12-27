# Changelog

## [0.8.0](https://github.com/nunoh/uSwitch/compare/v0.7.0...v0.8.0) (2026-12-27)


### ✨ Features

* redesign settings and add a thumbnail size slider ([#38](https://github.com/nunoh/uSwitch/issues/38)) ([f88c83a](https://github.com/nunoh/uSwitch/commit/f88c83a544eca0d55ecf96b8adab584affa1129a))

## [0.7.0](https://github.com/nunoh/uSwitch/compare/v0.6.0...v0.7.0) (2026-12-24)


### ✨ Features

* add an Omarchy plugin and rework the README ([ac376f0](https://github.com/nunoh/uSwitch/commit/ac376f08d1c382e5c285fa856a0ea73e8a30765b))

## [0.6.0](https://github.com/nunoh/uSwitch/compare/v0.5.0...v0.6.0) (2026-12-17)


### ✨ Features

* new app icon ([#24](https://github.com/nunoh/uSwitch/issues/24)) ([d6ae204](https://github.com/nunoh/uSwitch/commit/d6ae204406109f1f3aaaf1663cd3321b4d7a6e48))
* jump straight to a window with Cmd+1 to Cmd+9 while the switcher is open ([#19](https://github.com/nunoh/uSwitch/issues/19)) ([e6f95c5](https://github.com/nunoh/uSwitch/commit/e6f95c50a51ae0ffd6a3961fa9b3d92fa220d841))
* hold Fn to keep cycling through minimized windows, or add Fn to the shortcut to cycle through all windows ([#19](https://github.com/nunoh/uSwitch/issues/19)) ([e6f95c5](https://github.com/nunoh/uSwitch/commit/e6f95c50a51ae0ffd6a3961fa9b3d92fa220d841))
* see size and opacity changes in a live preview in Settings → Appearance ([#19](https://github.com/nunoh/uSwitch/issues/19)) ([e6f95c5](https://github.com/nunoh/uSwitch/commit/e6f95c50a51ae0ffd6a3961fa9b3d92fa220d841))
* minimize and close windows on other Spaces, and press Cmd+M again to restore a minimized window ([#21](https://github.com/nunoh/uSwitch/issues/21)) ([ab3b974](https://github.com/nunoh/uSwitch/commit/ab3b974f963735f0dcb9dbf9c404308b09239160))
* list empty Spaces in the all-Spaces overview ([#21](https://github.com/nunoh/uSwitch/issues/21)) ([ab3b974](https://github.com/nunoh/uSwitch/commit/ab3b974f963735f0dcb9dbf9c404308b09239160))
* get new features early with "Receive beta updates" in Settings ([#20](https://github.com/nunoh/uSwitch/issues/20)) ([5121577](https://github.com/nunoh/uSwitch/commit/51215778ad6dd5f8f0a5bc26bb7132053c4ed8e4))
* show release notes in the update window ([#22](https://github.com/nunoh/uSwitch/issues/22)) ([1701d9f](https://github.com/nunoh/uSwitch/commit/1701d9fc390e3864e3d9484da4b7504ee12fc68c))


### 🐛 Fixes

* show current thumbnails each time the switcher opens ([#25](https://github.com/nunoh/uSwitch/issues/25)) ([32d95fc](https://github.com/nunoh/uSwitch/commit/32d95fcc5829821d380b2793dd0b100c13b08e79))
* keep Cmd+Tab working when an app stops responding ([#23](https://github.com/nunoh/uSwitch/issues/23)) ([d50c3a5](https://github.com/nunoh/uSwitch/commit/d50c3a55af5f555c6ffe1507b76dda02931fd4b3))

## [0.5.0](https://github.com/nunoh/uSwitch/compare/v0.4.0...v0.5.0) (2026-09-29)


### ✨ Features

* install signed updates in app with Sparkle ([#17](https://github.com/nunoh/uSwitch/issues/17)) ([e8ab716](https://github.com/nunoh/uSwitch/commit/e8ab716e0ef25f9a082e876fd0226eeb8459cc05))

## [0.4.0](https://github.com/nunoh/uSwitch/compare/v0.3.1...v0.4.0) (2026-09-29)


### ✨ Features

* cycle minimized windows with Fn ([#15](https://github.com/nunoh/uSwitch/issues/15)) ([6246fc8](https://github.com/nunoh/uSwitch/commit/6246fc83e9f32901a03781147d20666128324e36))
* set up both permissions from one window ([#13](https://github.com/nunoh/uSwitch/issues/13)) ([913802f](https://github.com/nunoh/uSwitch/commit/913802f4c334302e1e51264e27f23e34393d0acc))

## [0.3.1](https://github.com/nunoh/uSwitch/compare/v0.3.0...v0.3.1) (2026-09-26)


### 🐛 Fixes

* keep macOS permissions across updates ([#10](https://github.com/nunoh/uSwitch/issues/10)) ([92b64ba](https://github.com/nunoh/uSwitch/commit/92b64ba84ad4bf7d70a3eab6a1a20ab96c604f50))

## [0.3.0](https://github.com/nunoh/uSwitch/compare/v0.2.0...v0.3.0) (2026-09-26)

### ✨ Features
- All-Spaces overview on <kbd>Option</kbd>+<kbd>Tab</kbd>, grouping windows by Space with the current Space marked
- Press S or Cmd+F while the switcher is open to toggle the all-Spaces overview on and off, keeping the selected window
- Settings window (menu bar → Settings…, or Cmd+, while the switcher is open) with a shortcut recorder for both hotkeys, minimized-window behaviour, thumbnail size, overview scaling, flick delay, and the update check; persisted in UserDefaults and applied live
- Minimized windows stay in the switcher as a compact icon + title strip below the active tiles, shown but skipped by the Tab cycle
- Selecting a minimized window restores it; selecting a window on another Space switches to that Space
- Cmd+Q, Cmd+W, and Cmd+M quit, close, or minimize the selected window while the switcher stays open
- Daily check for a newer release, with "Update Available" and "Check for Updates…" in the menu bar
- GNOME Shell extension port, including the flick past the switcher without flashing the popup
- Install with Homebrew: `brew install --cask nunoh/tap/uswitch`

### 🔧 Improvements
- Cmd+Minimize moves the tile into the minimized strip instead of dropping it
- All-Spaces overview renders sections in Space order (current marked, not moved to the front)
- All-Spaces overview starts on the current Space and renders other Spaces slightly smaller
- All-Spaces overview tints the current Space's section subtly, in addition to the "current" badge
- Minimized strip shows smaller text that scales down to fit before truncating
- Overlay scrolls vertically when it is taller than the screen, with indicators hidden so the scrollbar no longer flashes during expansion
- Releases ship as a DMG and zip with SHA-256 checksums and a build attestation

### 🐛 Fixes
- Window titles keep one font size; long titles truncate in the middle instead of shrinking
- Switch between windows of the same app in Chrome
- Raise the exact window instead of matching by title
- Hide agent apps and floating panels from the switcher
- Hide Chromium internal (empty-title helper) windows from the switcher
- Scope the switcher to the current display's Space, and always read the current Space live
- Fall back to legacy activation when the source app refuses to yield
- Set the accessory activation policy before permission checks
- Restore front-to-back (MRU) window order so a single switcher press moves to the previous window again
- All-Spaces overview no longer lists leftover WindowServer surfaces (Calendar kept a dozen) as phantom windows
- All-Spaces overview lists windows that live on other Spaces again
- GNOME: Shift+Tab cycles backward

## 0.2.0 (2026-04-28)

### ✨ Features
- About panel with version and GitHub links
- Changelog viewer

### 🔧 Improvements
- Multi-row overlay when tiles overflow the screen
- Space-aware window list (no stale entries after switching Spaces)
- Cmd+W closes About / Changelog
- Cmd+Q no longer quits from the menu

## 0.1.0 (2026-04-27)

### ✨ Features
- HyperSwitch-style Cmd+Tab replacement: live window thumbnails for the current Space
- Tiles show the app icon overlaid on the window thumbnail, with the title underneath
- Esc cancels the switcher and is swallowed — won't leak to system shortcuts (e.g. iTerm Cmd+Esc)
- Cmd+Shift+Tab cycles backward
- Background thumbnail cache keeps the overlay opening instantly; refreshed silently as you switch apps
- Menu bar icon with Quit

### 🏗️ Under the hood
- Swift Package executable targeting macOS 13+
- `make cloc` target for line counts
