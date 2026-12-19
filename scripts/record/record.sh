#!/bin/bash
# Records the README clips in docs/media with the running uSwitch (or the
# installed one, if none runs).
#
# It takes over the screen for a few minutes: do not touch the keyboard or
# the mouse while it runs. It needs a 1440x900 point display, two Spaces with
# the current one on the right, and Accessibility and Screen Recording
# permission for the terminal. Turn on Do Not Disturb first.
#
# It hides your other apps, opens a demo scene (Safari, TextEdit, Calculator,
# Preview and Maps), records each clip, and puts everything back at the end.
#
#   scripts/record/record.sh            # all clips
#   scripts/record/record.sh jump quit  # only these clips
#   scripts/record/record.sh scene      # set up the scene and leave it
#
# Open Maps once by hand first: its first launch asks for your location.
set -euo pipefail
cd "$(dirname "$0")/../.."
here=$PWD/scripts/record
work=${RECORD_WORK:-$(mktemp -d -t uswitch-record)}
bin=$work/bin scene=$work/scene clips=$work/clips
mkdir -p "$bin" "$scene" "$clips"
all=(switch minimize overview quit jump)
wanted=("${@:-${all[@]}}")
apps=Safari,TextEdit,Calculator,Preview,Maps

say() { printf '\033[1m==> %s\033[0m\n' "$*"; }
die() { echo "error: $*" >&2; exit 1; }

say "Building the tools in $work"
for t in drive win check pill art; do
  [ "$bin/$t" -nt "$here/$t.swift" ] || swiftc -O -suppress-warnings -o "$bin/$t" "$here/$t.swift"
done
"$bin/art" "$here/content" "$scene"

"$bin/check" | grep -q 'accessibility true screenRecording true postEvents true' \
  || die "the terminal needs Accessibility and Screen Recording permission"
read -r space spaces < <("$bin/win" spaces)
[ "$spaces" -ge 2 ] && [ "$space" -ge 2 ] || die "make two Spaces and start on the second one"
"$bin/check" | grep -q 'screen (0.0, 0.0, 1440.0, 900.0) 2.0' || die "the display must be 1440x900 points at 2x"

# --- Put the Mac back the way it was, whatever happens -----------------------

for app in Safari TextEdit Calculator Preview Maps; do
  pgrep -x "$app" >/dev/null && die "quit $app first: the scene opens its own windows"
done
uswitch_was_running=$(pgrep -x uswitch >/dev/null && echo yes || echo no)
textedit_light=$(defaults read com.apple.TextEdit AlwaysLightBackground 2>/dev/null || echo unset)

restore_default() { # domain key old-value
  if [ "$3" = unset ]; then defaults delete "$1" "$2" 2>/dev/null || true
  else defaults write "$1" "$2" -int "$3"; fi
}

restore() {
  set +e
  say "Putting the Mac back"
  "$bin/drive" cmd- >/dev/null 2>&1
  for app in Safari TextEdit Calculator Preview Maps; do "$bin/win" quit "$app"; done
  sleep 2
  restore_default com.apple.TextEdit AlwaysLightBackground "$textedit_light"
  [ "$uswitch_was_running" = yes ] || pkill -x uswitch
  [ -n "${backdrop:-}" ] && kill "$backdrop"
  "$bin/win" unhide "$work/hidden.txt"
  [ -n "${awake:-}" ] && kill "$awake"
}
trap restore EXIT
[ "${wanted[0]}" = scene ] && trap - EXIT # set up the scene and leave it, to debug

caffeinate -dis & awake=$!

# --- The scene ----------------------------------------------------------------
# Space A (the current one): Safari, two TextEdit notes and Calculator, plus two
# minimized notes for the strip under the thumbnails. No app has windows on
# both Spaces, or the overview leaves out its windows on the other Space.
# Space B (on the left): Maps and a picture in Preview.

say "Setting up the scene"
defaults write com.apple.TextEdit AlwaysLightBackground -int 1
rm -f "$work/hidden.txt"
hide_others() { "$bin/win" hide-except "$apps" "$work/hidden.txt" >/dev/null; }
hide_others
"$bin/win" backdrop & backdrop=$!
pgrep -x uswitch >/dev/null || open -a uSwitch
sleep 2

winid() { # app [title] -> window id, waiting for the window to show up
  local w
  for _ in $(seq 40); do
    w=$("$bin/win" idof "$@"); [ -n "$w" ] && { echo "$w"; return; }
    sleep 0.25
  done
  die "no window for $*"
}

open_note() { # name x y w h
  open -a TextEdit "$scene/$1.rtf"
  local w; w=$(winid TextEdit "$1"); "$bin/win" set "$w" "$2" "$3" "$4" "$5"; echo "$w"
}

open_calculator() {
  open -a Calculator
  local w; w=$(winid Calculator); "$bin/win" set "$w" 1010 260 230 408; echo "$w"
}

"$bin/win" space left; sleep 1.5
open "maps://?ll=35.0116,135.7681&z=14&t=m"
maps=$(winid Maps Maps); sleep 3; "$bin/win" set "$maps" 150 70 780 560
open -a Preview "$scene/Sunset.png"
sunset=$(winid Preview Sunset); "$bin/win" set "$sunset" 600 230 708 420
"$bin/win" space right; sleep 1.5

open -a Safari "https://commons.wikimedia.org/wiki/File:Fronalpstock_big.jpg"
safari=$(winid Safari Fronalpstock); "$bin/win" set "$safari" 300 70 900 600
calc=$(open_calculator)
recipe=$(open_note Recipe 830 110 420 460)
shop=$(open_note "Shopping list" 170 130 430 470)
weekend=$(open_note "Weekend plan" 400 160 430 420)
gifts=$(open_note "Gift ideas" 450 190 400 380)
"$bin/win" min "$weekend" >/dev/null; "$bin/win" min "$gifts" >/dev/null
sleep 6 # let Safari finish loading the picture

order() { # front-to-back: Safari, Shopping list, Recipe, Calculator
  for w in "$@"; do "$bin/win" raise "$w"; sleep 0.3; done
  sleep 0.7
}
# Some apps, like a terminal that prints output, show themselves again.
home() { hide_others; order "$calc" "$recipe" "$shop" "$safari"; }

# Warm up: uSwitch caches a thumbnail of each window the first time it opens.
home
"$bin/drive" park cmd+ wait:0.3 tab wait:1.5 esc wait:0.2 cmd- >/dev/null
"$bin/win" space left; sleep 1.5; "$bin/win" raise "$maps"; sleep 1
"$bin/win" space right; sleep 1.5; home

[ "${wanted[0]}" = scene ] && exit 0

# --- The clips ----------------------------------------------------------------

rec() { # clip seconds drive-steps...
  local clip=$1 secs=$2; shift 2
  rm -f "$clips/$clip.mov"
  perl -MTime::HiRes=time -e 'printf "%.3f\n", time' >"$clips/$clip.start"
  screencapture -v -V "$secs" -x "$clips/$clip.mov" & local cap=$!
  sleep 1.8
  if ! "$bin/drive" park "$@" >"$clips/$clip.log"; then
    wait "$cap"; cat "$clips/$clip.log"; die "clip $clip went wrong"
  fi
  wait "$cap"
}

for clip in "${wanted[@]}"; do
  say "Recording $clip"
  home
  "$bin/drive" order:Safari,TextEdit,TextEdit,Calculator | grep order || die "wrong window order before $clip"
  case $clip in
    switch)
      rec switch 7 cmd+ wait:0.35 tab wait:0.9 tab wait:1.0 cmd- wait:0.8 front:TextEdit
      ;;
    minimize)
      rec minimize 12 cmd+ wait:0.35 tab wait:1.0 m wait:1.3 fn wait:0.7 fn wait:0.7 fn wait:0.9 esc wait:0.3 cmd- wait:0.5 front:Safari
      "$bin/win" unmin "$shop" >/dev/null; sleep 1
      ;;
    overview)
      rec overview 12 cmd+ wait:0.35 tab wait:1.1 s wait:1.3 tab wait:0.6 tab wait:0.6 tab wait:1.0 cmd- wait:1.6 front:Preview
      "$bin/win" space right; sleep 1.5
      ;;
    quit)
      hide_others; order "$recipe" "$shop" "$calc" "$safari"
      "$bin/drive" order:Safari,Calculator,TextEdit,TextEdit | grep order || die "wrong window order before quit"
      rec quit 10 cmd+ wait:0.35 tab wait:1.2 q wait:1.4 w wait:1.4 cmd- wait:0.8 gone:Calculator front:TextEdit
      calc=$(open_calculator)
      shop=$(open_note "Shopping list" 170 130 430 470)
      ;;
    jump)
      rec jump 9 cmd+ wait:0.35 tab wait:1.1 3 wait:1.0 cmd- wait:0.7 cmd+ wait:0.35 tab wait:1.0 3 wait:1.0 cmd- wait:0.8
      ;;
    *) die "unknown clip $clip" ;;
  esac
done

say "Making the GIFs"
python3 "$here/compose.py" "$clips" "$bin/pill" docs/media "${wanted[@]}"
say "Done: docs/media"
