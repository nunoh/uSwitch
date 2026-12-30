# Platform support

What each version of uSwitch can do. For contributors: use it to see where the platforms differ.

| Feature | macOS | Omarchy | GNOME |
| --- | --- | --- | --- |
| One tile per window, with thumbnails | ✅ Still images, from a cache | ✅ Still images, taken on open | ✅ Live previews |
| Next · previous window | ✅ | ✅ | ✅ |
| Release to switch · <kbd>Esc</kbd> to cancel | ✅ | ✅ | ✅ |
| Minimized windows listed and restored | ✅ | ✅ The windows in Omarchy's dock | ❌ |
| Step through minimized windows | ✅ <kbd>Fn</kbd> | ✅ Arrow keys | ❌ |
| Other Spaces or workspaces | ✅ <kbd>S</kbd> or <kbd>Option</kbd>+<kbd>Tab</kbd> | ✅ <kbd>S</kbd> or <kbd>F</kbd> | ❌ Current workspace only |
| Close a window · quit an app | ✅ | ✅ Quit closes all of the app's windows | ❌ |
| Minimize or restore from the switcher | ✅ | ✅ | ❌ |
| Jump by number | ✅ <kbd>Cmd</kbd>+<kbd>1</kbd>…<kbd>9</kbd> | ✅ <kbd>1</kbd>…<kbd>9</kbd> | ❌ |
| Opens on the screen in use | ✅ Under the pointer | ✅ Focused monitor | ✅ Current monitor |
| Pick with the mouse | ✅ | ✅ | ❌ |
| <kbd>Esc</kbd> never reaches other apps | ✅ | ✅ Through a Hyprland submap | ✅ |
| Settings | ✅ Settings window | ⚠️ Config variables, and the size in the QML | ❌ |
| Change the opening shortcut | ✅ In Settings | ✅ <kbd>Super</kbd> or <kbd>Alt</kbd>, in the config | ❌ <kbd>Alt</kbd> or <kbd>Super</kbd>+<kbd>Tab</kbd> |
| Automatic updates | ✅ Signed | ❌ Run `make install-omarchy` again | ❌ Run the install again |
| Send a window to another Space | 🚧 In progress | ❌ | ❌ |

## Closing the gap on Omarchy

1. **Live thumbnails.** Set `live: true` on the `ScreencopyView` while the switcher is open.
2. **Send to another workspace.** Hyprland can do it directly: `hyprctl dispatch movetoworkspacesilent N,address:…`.
3. **No blank tiles.** Keep the last image of each window, and show it first.
4. **Settings.** A config file, such as `~/.config/uswitch/config.json`, for the hold key, overview key, minimized windows and thumbnail size.
5. **Updates.** Publish the plugin, so updates come through Omarchy.
