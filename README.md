<p align="center">
  <img src="docs/media/icon.png" width="96" height="96" alt="uSwitch">
</p>

<h1 align="center">uSwitch</h1>

**Switch windows, not apps.** uSwitch replaces <kbd>Cmd</kbd>+<kbd>Tab</kbd> with a thumbnail of every open window.

Small, native, and open source, for macOS and Linux.

```sh
brew install --cask nunoh/tap/uswitch
```

[Download](https://github.com/nunoh/uSwitch/releases/latest) · [Features](#features) · [Platforms](#supported-platforms) · [Install](#install) · [Shortcuts](#shortcuts) · [Settings](#settings)

![Hold Command and tap Tab: a row of window thumbnails opens, the selection moves along it, and releasing Command raises the selected window](docs/media/switch.gif)

## Why not the built-in Cmd+Tab?

| 🍎 macOS <kbd>Cmd</kbd>+<kbd>Tab</kbd> | <img src="docs/media/icon.png" width="20" height="20" align="absmiddle" alt=""> uSwitch |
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
    <td align="center" width="50%"><a href="docs/media/quit.gif"><img src="docs/media/quit.gif" width="400" alt="Command Q quits Calculator and Command W closes a text window while the switcher stays open"></a><br><b>Close one window</b><br><kbd>Cmd</kbd>+<kbd>W</kbd> closes the window, <kbd>Cmd</kbd>+<kbd>Q</kbd> quits the app.</td>
    <td align="center" width="50%"><a href="docs/media/jump.gif"><img src="docs/media/jump.gif" width="400" alt="With the switcher open, Command 3 raises the third window at once, without releasing Command"></a><br><b>Jump by number</b><br>Press <kbd>Cmd</kbd>+<kbd>1</kbd> to <kbd>9</kbd> to go straight to a window.</td>
  </tr>
</table>

- **Quick taps stay quick.** Set a flick delay, and a fast tap switches without showing the popup.
- **Your Escape key is safe.** Cancel with <kbd>Esc</kbd> without triggering <kbd>Cmd</kbd>+<kbd>Esc</kbd> in iTerm or other apps.
- **Native code, no Electron.** Swift on macOS, a Shell extension on GNOME.

## Supported platforms

| Platform | Status | Requirements |
| --- | --- | --- |
| [macOS](#macos) | Full feature set | macOS 13 or later, Apple Silicon |
| [GNOME](#gnome) | Core switcher, current workspace only | GNOME Shell 48–50 |
| Hyprland (Omarchy) | Coming soon | |

The clips above show the macOS app.

## Install

### macOS

```sh
brew install --cask nunoh/tap/uswitch
```

Or download the `.dmg` from [Releases](https://github.com/nunoh/uSwitch/releases/latest) and drag `uSwitch.app` into `/Applications`.

You can also [verify the download](RELEASING.md#verifying-a-download) or [build from source](#build-from-source).

On first launch, a setup window asks for two permissions:

- **Accessibility**, to catch <kbd>Cmd</kbd>+<kbd>Tab</kbd> before the system does.
- **Screen Recording**, to draw the thumbnails. It needs a restart, and the setup window has a button for that.

#### If macOS blocks the app

Releases are not notarized, so macOS blocks the first launch of a manual download. Homebrew skips this step.

Open **System Settings → Privacy & Security**, scroll to **Security**, and click **Open Anyway**, then **Open**.

On a managed Mac, that button may not be available. Remove the quarantine flag instead (no admin rights needed):

```sh
xattr -dr com.apple.quarantine /Applications/uSwitch.app
```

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

**Open the switcher**

| Key | Action |
| --- | --- |
| <kbd>Cmd</kbd>+<kbd>Tab</kbd> | Windows of the current Space |
| <kbd>Option</kbd>+<kbd>Tab</kbd> | Windows of all Spaces |
| Add <kbd>Shift</kbd> to either | Open and cycle backward |

**While it is open**

| Key | Action |
| --- | --- |
| <kbd>Tab</kbd> | Cycle forward |
| <kbd>Shift</kbd>+<kbd>Tab</kbd> | Cycle backward |
| <kbd>Fn</kbd> | Cycle through minimized windows |
| <kbd>Cmd</kbd>+<kbd>1</kbd>…<kbd>9</kbd> | Switch straight to that window of the current Space |
| <kbd>S</kbd> or <kbd>Cmd</kbd>+<kbd>F</kbd> | Show or hide the other Spaces |
| <kbd>Cmd</kbd>+<kbd>Q</kbd> | Quit the selected app |
| <kbd>Cmd</kbd>+<kbd>W</kbd> | Close the selected window |
| <kbd>Cmd</kbd>+<kbd>M</kbd> | Minimize the selected window, or restore a minimized one |
| <kbd>Cmd</kbd>+<kbd>,</kbd> | Open Settings |
| Release <kbd>Cmd</kbd> or <kbd>Option</kbd> | Raise the selected window |
| <kbd>Esc</kbd> | Cancel, without triggering system shortcuts |

You can change the two shortcuts that open the switcher in [Settings](#settings).

Add <kbd>Fn</kbd> as you open it, or hold it while it is open, to step through minimized windows.

### GNOME shortcuts

| Key | Action |
| --- | --- |
| <kbd>Alt</kbd>+<kbd>Tab</kbd> or <kbd>Super</kbd>+<kbd>Tab</kbd> | Open switcher / cycle forward |
| Add <kbd>Shift</kbd> | Cycle backward |
| Release <kbd>Alt</kbd> or <kbd>Super</kbd> | Raise selected window |
| <kbd>Esc</kbd> | Cancel |

The extension replaces GNOME's application and window switchers, and shows the windows of the current workspace.

## Settings

Open Settings from the menu bar icon, or press <kbd>Cmd</kbd>+<kbd>,</kbd> while the switcher is open. Changes apply at once. (macOS only)

<table>
  <tr>
    <td align="center" width="50%"><a href="docs/media/settings-general.png"><img src="docs/media/settings-general.png" width="400" alt="General settings: shortcuts, behavior, and updates"></a><br><b>General</b><br>Shortcuts, minimized windows, flick delay, and updates.</td>
    <td align="center" width="50%"><a href="docs/media/settings-appearance.png"><img src="docs/media/settings-appearance.png" width="400" alt="Appearance settings: a live preview of the switcher above the thumbnail controls"></a><br><b>Appearance</b><br>Thumbnail size and icon opacity, with a live preview.</td>
  </tr>
</table>

uSwitch checks for signed updates every day. Turn on **Receive beta updates** to get new features first.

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

See [SPEC.md](SPEC.md) for the intended behavior, and [gnome-extension/DEVELOPING.md](gnome-extension/DEVELOPING.md) to work on the GNOME extension.

## Why uSwitch?

[HyperSwitch](https://bahoom.com/hyperswitch) got window switching right, but it is no longer maintained.

[AltTab](https://alt-tab.app/) is active and far more configurable, but it can break <kbd>Cmd</kbd>+<kbd>Esc</kbd> in terminals ([#1217](https://github.com/lwouis/alt-tab-macos/issues/1217)).

uSwitch keeps HyperSwitch's simple model, in a small app that leaves your other shortcuts alone.

The "u" in the name is a µ, for a micro HyperSwitch.

## License

[MIT](LICENSE)
