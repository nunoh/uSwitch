# uSwitch

A window switcher with a thumbnail per window. `Sources/` is the macOS app and the reference for behaviour, `gnome-extension/` is the GNOME port, and `omarchy/` is the Omarchy shell plugin for Hyprland. `README.md` has install steps and shortcuts, `docs/PLATFORMS.md` what each platform can do, `SPEC.md` the design, and `RELEASING.md` how a change reaches users.

## Testing the Omarchy plugin

Someone is working on this desktop. Never open the switcher, send keys, move windows or restart the shell in their session. Use the nested Hyprland, which opens silently on workspace 9 with its own windows and keyboard focus:

```sh
omarchy/dev-session.sh start
omarchy/dev-session.sh ipc toggle              # open the switcher in there
omarchy/dev-session.sh run wtype s             # press a key in there
omarchy/dev-session.sh run grim /path/shot.png # screenshot of it, not of the desktop
omarchy/dev-session.sh reload                  # after a change to the QML
omarchy/dev-session.sh stop                    # always, when done
```

- It loads the plugin from this repo, so nothing needs installing. Its log is `$XDG_RUNTIME_DIR/usw-dev/shell.log`.
- Never run `grim`, `wtype` or `hyprctl dispatch` without `dev-session.sh run`: they would act on the real desktop.
- The nested session has no Hyprland submap or Super+Tab binds. `ipc next` stands in for the chord.
- `make test-omarchy` tests the window list and layout logic in `SwitcherModel.js` without a desktop. Put new logic there when it needs no QML.
- `make install-omarchy` changes the user's own config, and `omarchy-restart-shell` restarts their bar. Leave both to them, or ask first.
