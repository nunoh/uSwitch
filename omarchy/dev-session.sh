#!/bin/bash
# A nested Hyprland to try the Omarchy plugin in, away from the desktop in use.
#
#   omarchy/dev-session.sh start        open it silently on workspace 9
#   omarchy/dev-session.sh run <cmd>    run a command inside it (grim, wtype, hyprctl)
#   omarchy/dev-session.sh ipc <call>   call the plugin (toggle, next, overview, cancel)
#   omarchy/dev-session.sh reload       load the plugin's code again
#   omarchy/dev-session.sh stop         close it and everything in it
#
# It loads the plugin from this repo, not the installed copy. USWITCH_DEV_WORKSPACE
# picks another workspace.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
host_runtime=${USWITCH_HOST_RUNTIME:-$XDG_RUNTIME_DIR}
host_display=${WAYLAND_DISPLAY:-wayland-1}
# Short, because Hyprland refuses a long socket path.
run=$host_runtime/usw-dev
workspace=${USWITCH_DEV_WORKSPACE:-9}

inside() {
  [[ -d $run/hypr ]] || { echo "not running: $0 start" >&2; exit 1; }
  local display
  display=$(find "$run" -maxdepth 1 -name 'wayland-*' ! -name '*.lock' -printf '%f\n' | head -n1)
  env -u DISPLAY XDG_RUNTIME_DIR="$run" WAYLAND_DISPLAY="$display" \
    HYPRLAND_INSTANCE_SIGNATURE="$(ls "$run/hypr" | head -n1)" "$@"
}

start_shell() {
  inside setsid quickshell -p "$run/shell" --no-color >"$run/shell.log" 2>&1 </dev/null &
  echo $! >"$run/shell.pid"
}

case ${1:-} in
  start)
    [[ ! -d $run ]] || { echo "already running: $0 stop" >&2; exit 1; }
    mkdir -m700 "$run"
    mkdir "$run/shell"
    for part in Commons Ui services plugins; do ln -s "$OMARCHY_PATH/shell/$part" "$run/shell/$part"; done
    cat >"$run/shell/shell.qml" <<QML
import QtQuick
import Quickshell
ShellRoot {
  id: root
  property var switcher
  Component.onCompleted: {
    var c = Qt.createComponent("file://$repo/omarchy/nuno.uswitch/Switcher.qml")
    if (c.status === Component.Ready) root.switcher = c.createObject(null, {})
    else console.error(c.errorString())
  }
}
QML
    cat >"$run/hyprland.lua" <<'LUA'
hl.monitor({ output = "", mode = "1920x1080@60", position = "0x0", scale = 1 })
hl.config({ misc = { disable_hyprland_logo = true, disable_splash_rendering = true } })
hl.layer_rule({ match = { namespace = "^omarchy-uswitch$" }, blur = true, ignore_alpha = 0.2, no_anim = true, animation = "none" })
LUA
    # The NO_SD variables and the private bus keep it from handing its own
    # display to the real session's services.
    cat >"$run/start" <<SH
#!/bin/bash
export WAYLAND_DISPLAY=$host_runtime/$host_display XDG_RUNTIME_DIR=$run HYPRLAND_NO_SD_VARS=1 HYPRLAND_NO_SD_NOTIFY=1
unset DISPLAY HYPRLAND_INSTANCE_SIGNATURE NOTIFY_SOCKET
echo \$\$ >$run/hyprland.pid
exec dbus-run-session -- Hyprland --config $run/hyprland.lua >$run/hyprland.log 2>&1
SH
    chmod +x "$run/start"
    hyprctl dispatch "hl.dsp.exec_cmd('$run/start', { workspace = '$workspace silent', float = true, size = {1920,1080}, no_initial_focus = true, render_unfocused = true })" >/dev/null
    for _ in {1..50}; do
      if [[ -d $run/hypr ]] && inside hyprctl monitors 2>/dev/null | grep -q Monitor; then
        for spec in "1 Music" "1 Notes" "2 Editor" "2 Browser" "2 Logs" "3 Files"; do
          inside hyprctl dispatch "hl.dsp.exec_cmd('foot -T ${spec#* } sh -c \"ls -la /usr/bin | head -40; sleep infinity\"', { workspace = '${spec%% *} silent' })" >/dev/null
        done
        inside hyprctl dispatch "hl.dsp.focus({ workspace = '2' })" >/dev/null
        start_shell
        sleep 2
        echo "running on workspace $workspace, logs in $run"
        exit 0
      fi
      sleep 0.2
    done
    echo "it did not start, see $run/hyprland.log" >&2
    exit 1 ;;
  run) shift; inside "$@" ;;
  ipc) shift; inside qs ipc --pid "$(<"$run/shell.pid")" call nuno.uswitch "$@" ;;
  reload) kill "$(<"$run/shell.pid")" 2>/dev/null || true; sleep 0.5; start_shell; sleep 2 ;;
  stop)
    [[ -d $run ]] || exit 0
    kill "$(<"$run/shell.pid")" 2>/dev/null || true
    inside hyprctl dispatch 'hl.dsp.exit()' >/dev/null 2>&1 || true
    sleep 1
    kill "$(<"$run/hyprland.pid")" 2>/dev/null || true
    rm -rf "$run" ;;
  *) sed -n '2,13s/^# \{0,1\}//p' "$0"; exit 2 ;;
esac
