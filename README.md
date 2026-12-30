<p align="center">
  <img src="docs/media/icon.png" width="96" height="96" alt="uSwitch">
</p>

<h1 align="center">uSwitch</h1>

**Switch windows, not apps.** uSwitch replaces <kbd>Cmd</kbd>+<kbd>Tab</kbd> with a thumbnail of every open window.

Small, native, and open source, for macOS and Linux.

```sh
brew install --cask nunoh/tap/uswitch
```

On Linux? See the install steps for [Omarchy](#omarchy) and [GNOME](#gnome).

[Download](https://github.com/nunoh/uSwitch/releases/latest) · [Why uSwitch](#why-uswitch) · [Features](#features) · [Install](#install) · [Shortcuts](#shortcuts) · [Settings](#settings) · [Alternatives](#alternatives)

<p align="center"><img src="docs/media/switch.gif" width="680" alt="Hold Command and tap Tab: a row of window thumbnails opens, the selection moves along it, and releasing Command raises the selected window"></p>

## Why uSwitch?

| macOS <kbd>Cmd</kbd>+<kbd>Tab</kbd> | <img src="docs/media/icon.png" width="20" height="20" align="absmiddle" alt=""> uSwitch |
| --- | --- |
| ❌ Switches apps. Three Safari windows are one icon. | ✅ Switches windows. Three Safari windows are three tiles. |
| ❌ Apps with only minimized windows open to nothing. | ✅ Lists minimized windows and restores them. |
| ❌ Shows icons, so you guess which window you get. | ✅ Shows a thumbnail and the title of each window. |
| ❌ Mixes all Spaces and jumps between them. | ✅ Current Space first. Tap <kbd>S</kbd> for the others. |
| ❌ Quits or hides a whole app. | ✅ Also closes or minimizes one window. |
| ❌ Has no settings. | ✅ Lets you change shortcuts, size and behavior. |

## Features

<table>
  <tr>
    <td align="center" width="50%"><a href="docs/media/minimize.gif"><img src="docs/media/minimize.gif" width="400" alt="Command M sends the selected thumbnail into the minimized strip, and Fn steps through the strip"></a><br><b>Minimized windows stay in view</b><br><kbd>Cmd</kbd>+<kbd>M</kbd> minimizes, <kbd>Fn</kbd> steps through them.</td>
    <td align="center" width="50%"><a href="docs/media/overview.gif"><img src="docs/media/overview.gif" width="400" alt="The switcher opens with the windows of one Space, S adds the other Space, and releasing Command goes to a window there"></a><br><b>One Space, or all of them</b><br>Tap <kbd>S</kbd> to show or hide your other Spaces.</td>
  </tr>
  <tr>
    <td align="center" width="50%"><a href="docs/media/quit.gif"><img src="docs/media/quit.gif" width="400" alt="Command W closes the Wikipedia window and Command Q quits Calculator while the switcher stays open"></a><br><b>Close or quit from the switcher</b><br><kbd>Cmd</kbd>+<kbd>W</kbd> closes the window, <kbd>Cmd</kbd>+<kbd>Q</kbd> quits the app.</td>
    <td align="center" width="50%"><a href="docs/media/jump.gif"><img src="docs/media/jump.gif" width="400" alt="With the switcher open, Command 3 raises the third window at once, without releasing Command"></a><br><b>Jump by number</b><br>Press <kbd>Cmd</kbd>+<kbd>1</kbd> to <kbd>9</kbd> to go straight to a window.</td>
  </tr>
  <tr>
    <td align="center" width="50%"><a href="docs/media/spaces.gif"><img src="docs/media/spaces.gif" width="400" alt="Option Tab opens the windows of every Space, grouped under a label for each Space"></a><br><b>Spaces at a glance</b><br><kbd>Option</kbd>+<kbd>Tab</kbd> shows every Space, grouped and labelled.</td>
    <td align="center" width="50%"><a href="docs/media/settings-appearance.png"><img src="docs/media/settings-appearance.png" height="250" alt="Appearance settings: a live preview of the switcher above sliders for the thumbnail size, the other Spaces and the minimized icons"></a><br><b>Make it yours</b><br>Shortcuts, sizes and more, with a live preview.</td>
  </tr>
</table>

- **Your shortcuts.** Change the keys that open the switcher in Settings.
- **Opens at once, without flicker.** Thumbnails are already in place, not blank tiles that fill in.
- **Not only macOS.** Runs on Hyprland as an Omarchy plugin, and on Linux as a GNOME extension.

## Supported platforms

| Platform | Status | Requirements |
| --- | --- | --- |
| [macOS](#macos) | All features | macOS 13 or later, Apple Silicon |
| [Omarchy](#omarchy) | All but Settings and automatic updates | Omarchy on Hyprland 0.57 or later |
| [GNOME](#gnome) | Basic switcher, current workspace only | GNOME Shell 48–50 |

See [docs/PLATFORMS.md](docs/PLATFORMS.md) for each feature on each platform.

The clips above show the macOS app.

## Install

### macOS

```sh
brew install --cask nunoh/tap/uswitch
```

Or download the `.dmg` from [Releases](https://github.com/nunoh/uSwitch/releases/latest) and drag `uSwitch.app` into `/Applications`. You can [verify it](RELEASING.md#verifying-a-download) first.

On first launch, uSwitch asks for two permissions:

- **Accessibility**, to catch <kbd>Cmd</kbd>+<kbd>Tab</kbd> before the system does.
- **Screen Recording**, to draw the thumbnails. It applies after a restart, from a button in the setup window.

#### If macOS blocks the app

> [!NOTE]
> Releases are not notarized, so macOS blocks the first launch of a download. Homebrew installs are not blocked.
>
> Open **System Settings → Privacy & Security**, scroll to **Security**, and click **Open Anyway**.
>
> On a managed Mac without that button, run this instead (no admin rights needed):
>
> ```sh
> xattr -dr com.apple.quarantine /Applications/uSwitch.app
> ```

### Omarchy

Tested on Omarchy with Hyprland 0.57 and Quickshell 0.3.

```sh
git clone --branch main https://github.com/nunoh/uSwitch.git
cd uSwitch
make install-omarchy
hyprctl reload && omarchy-restart-shell
```

`make install-omarchy` puts uSwitch in your config, so it starts with every login:

- It copies the plugin to `~/.config/omarchy/plugins/nuno.uswitch` and turns it on.
- It copies the key bindings to `~/.config/hypr/uswitch.lua`.
- It adds `require("hypr.uswitch")` to `~/.config/hypr/bindings.lua`.

After each update, run `make install-omarchy` and `omarchy-restart-shell` again.

> [!TIP]
> To hold <kbd>Alt</kbd> in place of <kbd>Super</kbd>, set `uswitch_hold = "ALT"` and `uswitch_hold_key = "Alt_L"` before the `require`.
>
> To make the switcher larger or smaller, change `sizeScale` in `omarchy/nuno.uswitch/Switcher.qml` before you install. It starts at `0.75` of the macOS sizes, which suits a 1080p monitor.

### GNOME

Tested on Ubuntu 26.04 with GNOME Shell 50.1 on Wayland.

```sh
git clone --branch main https://github.com/nunoh/uSwitch.git
cd uSwitch
make install-gnome-extension
gnome-extensions enable uswitch@nh.com
```

Log out and back in after each update, so GNOME Shell loads the new code.

The extension installs for the current user only, so do not use `sudo`.

## Shortcuts

### macOS shortcuts

| Key | Action |
| --- | --- |
| <kbd>Cmd</kbd>+<kbd>Tab</kbd> · <kbd>Option</kbd>+<kbd>Tab</kbd> | Open with this Space · all Spaces (add <kbd>Shift</kbd> to go backward) |
| <kbd>Tab</kbd> · <kbd>Shift</kbd>+<kbd>Tab</kbd> | Next · previous window |
| <kbd>Cmd</kbd>+<kbd>1</kbd>…<kbd>9</kbd> | Go straight to that window |
| <kbd>S</kbd> or <kbd>Cmd</kbd>+<kbd>F</kbd> | Show or hide the other Spaces |
| <kbd>Fn</kbd> | Step through minimized windows (hold it to keep going) |
| <kbd>Cmd</kbd>+<kbd>M</kbd> · <kbd>W</kbd> · <kbd>Q</kbd> | Minimize or restore · close the window · quit the app |
| <kbd>Cmd</kbd>+<kbd>,</kbd> | Open Settings |
| Release <kbd>Cmd</kbd> · <kbd>Esc</kbd> | Go to the selected window · cancel |

You can change the two shortcuts that open the switcher in [Settings](#settings).

### Omarchy shortcuts

| Key | Action |
| --- | --- |
| <kbd>Super</kbd>+<kbd>Tab</kbd> · <kbd>Super</kbd>+<kbd>Shift</kbd>+<kbd>Tab</kbd> | Open with this workspace, then next · previous window |
| Arrow keys | Move, including onto minimized windows |
| <kbd>S</kbd> or <kbd>F</kbd> | Show or hide the other workspaces |
| <kbd>1</kbd>…<kbd>9</kbd> | Go straight to that window |
| <kbd>Super</kbd>+<kbd>M</kbd> · <kbd>W</kbd> · <kbd>Q</kbd> | Minimize or restore · close the window · close all of the app's windows |
| Release <kbd>Super</kbd> · <kbd>Esc</kbd> | Go to the selected window · cancel |

Minimized windows are the ones in Omarchy's dock (<kbd>Super</kbd>+<kbd>M</kbd>).

While the switcher is open, these keys reach it, not the focused window.

### GNOME shortcuts

| Key | Action |
| --- | --- |
| <kbd>Alt</kbd>+<kbd>Tab</kbd> or <kbd>Super</kbd>+<kbd>Tab</kbd> | Open, then cycle forward (add <kbd>Shift</kbd> to go backward) |
| Release <kbd>Alt</kbd> or <kbd>Super</kbd> · <kbd>Esc</kbd> | Go to the selected window · cancel |

The extension replaces GNOME's switchers and shows the windows of the current workspace.

## Settings

Open Settings from the menu bar icon, or press <kbd>Cmd</kbd>+<kbd>,</kbd> while the switcher is open. Changes apply at once. (macOS only)

<table>
  <tr>
    <td align="center" width="50%"><a href="docs/media/settings-general.png"><img src="docs/media/settings-general.png" width="300" alt="General settings: shortcuts, behavior, and updates"></a><br><b>General</b><br>Shortcuts, minimized windows, flick delay, and updates.</td>
    <td align="center" width="50%"><a href="docs/media/settings-appearance.png"><img src="docs/media/settings-appearance.png" width="300" alt="Appearance settings: a live preview of the switcher above the thumbnail controls"></a><br><b>Appearance</b><br>Thumbnail size and icon opacity, with a live preview.</td>
  </tr>
</table>

uSwitch checks for signed updates every day. Turn on **Receive beta updates** to get new features first.

## Alternatives

Other window switchers for macOS, and how uSwitch differs.

| App | Why not |
| --- | --- |
| Mission Control | Built in, but made for the mouse. You can't step through windows with the keyboard. |
| [HyperSwitch](https://bahoom.com/hyperswitch) | Got the model right, but it is no longer maintained. |
| [AltTab](https://alt-tab.app/) | Active and very configurable, but it can break <kbd>Cmd</kbd>+<kbd>Esc</kbd> in terminals ([#1217](https://github.com/lwouis/alt-tab-macos/issues/1217)). |
| [Witch](https://manytricks.com/witch/) | Powerful, but paid, and built around a list of window titles. |
| [Contexts](https://contexts.co/) | Paid, and built around a sidebar and search. |
| [DockDoor](https://dockdoor.net/) | Free and active, but made for Dock previews first. |

The "u" in uSwitch is a µ, for a micro HyperSwitch: one simple model, in a small app that leaves your other shortcuts alone.

## Build from source

```sh
make dev      # debug build, signs with the local cert, runs in foreground
make bundle   # release build into dist/uSwitch.app
make release  # release build + versioned Apple Silicon zip
make dmg      # release build + versioned Apple Silicon zip and dmg
make install  # release build into /Applications and launches
```

Local builds use a stable self-signed certificate (`scripts/setup-cert.sh`), so macOS keeps the permissions.

- After a change to the Settings window, run `scripts/gen-settings-shots.sh` to update the screenshots.
- To record the feature clips again, run `make gifs`. It takes over the screen for a few minutes.

To work on the Omarchy plugin, see [omarchy/nuno.uswitch](omarchy/nuno.uswitch):

- `omarchy/dev-session.sh start` opens a separate Hyprland session with the plugin on workspace 9, so you can test it without touching your desktop. [AGENTS.md](AGENTS.md) shows how to use it.
- `make test-omarchy` tests the window list and layout in `SwitcherModel.js` (needs Node).
- `omarchy-shell nuno.uswitch dump false` prints the windows it would list (`true` for all workspaces).

To work on the GNOME extension, see [gnome-extension/DEVELOPING.md](gnome-extension/DEVELOPING.md).

## License

[MIT](LICENSE)
