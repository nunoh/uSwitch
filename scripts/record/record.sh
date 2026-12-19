#!/bin/bash
# Records the README clips in docs/media with the running uSwitch (or the
# installed one, if none runs).
#
# It takes over the screen for a few minutes: do not touch the keyboard or
# the mouse while it runs. It needs a 1440x900 point display, two Spaces with
# the current one on the right, and Accessibility and Screen Recording
# permission for the terminal. Turn on Do Not Disturb first.
#
# It hides your other apps, opens a demo scene (Safari, Weather, Calculator,
# Clock, Preview and Maps), records each clip, and puts everything back.
#
#   scripts/record/record.sh            # all clips
#   scripts/record/record.sh jump quit  # only these clips
#   scripts/record/record.sh scene      # set up the scene and leave it
#
# Before the first run, open Maps and Weather once by hand: their first launch
# asks for your location. In Weather, add Kyoto and leave it selected, so the
# clips never show your own city.
set -euo pipefail
cd "$(dirname "$0")/../.."
here=$PWD/scripts/record
work=${RECORD_WORK:-$(mktemp -d -t uswitch-record)}
bin=$work/bin scene=$work/scene clips=$work/clips
mkdir -p "$bin" "$scene" "$clips"
all=(switch minimize overview quit jump)
wanted=("${@:-${all[@]}}")
apps=Safari,Weather,Calculator,Clock,Preview,Maps
scene_apps=(Safari Weather Calculator Clock Preview Maps)

say() { printf '\033[1m==> %s\033[0m\n' "$*"; }
die() { echo "error: $*" >&2; exit 1; }

say "Building the tools in $work"
for t in drive win check pill art; do
  [ "$bin/$t" -nt "$here/$t.swift" ] || swiftc -O -suppress-warnings -o "$bin/$t" "$here/$t.swift"
done
# A free photo from Wikimedia Commons for Preview, or a drawn one when offline.
curl -fsSL -A uswitch-record -o "$scene/Sunflower.jpg" \
  "https://commons.wikimedia.org/wiki/Special:FilePath/Sunflower_from_Silesia2.jpg?width=1600" \
  || { "$bin/art" "$scene"; mv "$scene/Sunset.png" "$scene/Sunflower.jpg"; }

"$bin/check" | grep -q 'accessibility true screenRecording true postEvents true' \
  || die "the terminal needs Accessibility and Screen Recording permission"
read -r space spaces < <("$bin/win" spaces)
[ "$spaces" -ge 2 ] && [ "$space" -ge 2 ] || die "make two Spaces and start on the second one"
"$bin/check" | grep -q 'screen (0.0, 0.0, 1440.0, 900.0) 2.0' || die "the display must be 1440x900 points at 2x"

# --- Put the Mac back the way it was, whatever happens -----------------------

for app in "${scene_apps[@]}"; do
  pgrep -x "$app" >/dev/null && die "quit $app first: the scene opens its own windows"
done
uswitch_was_running=$(pgrep -x uswitch >/dev/null && echo yes || echo no)

restore() {
  set +e
  say "Putting the Mac back"
  "$bin/drive" cmd- >/dev/null 2>&1
  for app in "${scene_apps[@]}"; do "$bin/win" quit "$app"; done
  sleep 2
  [ "$uswitch_was_running" = yes ] || pkill -x uswitch
  [ -n "${backdrop:-}" ] && kill "$backdrop"
  "$bin/win" unhide "$work/hidden.txt"
  [ -n "${awake:-}" ] && kill "$awake"
}
trap restore EXIT
[ "${wanted[0]}" = scene ] && trap - EXIT # set up the scene and leave it, to debug

caffeinate -dis & awake=$!

# --- The scene ----------------------------------------------------------------
# Space A (the current one): two Safari windows, Weather and Calculator, plus a
# minimized Safari window and Clock for the strip under the thumbnails.
# Space B (on the left): Maps and a photo in Preview.
# No app has windows on both Spaces, or the overview leaves out its windows on
# the other Space.

commons=https://commons.wikimedia.org/wiki

say "Setting up the scene"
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

place() { # app title x y w h -> window id; an empty title takes any window
  local w; w=$(winid "$1" ${2:+"$2"}) || exit 1; "$bin/win" set "$w" "$3" "$4" "$5" "$6"; echo "$w"
}

# Safari opens a link as a tab in the open window, so "new" moves it to its own.
open_page() { # tab|new path title x y w h
  open -a Safari "$commons/$2"
  if [ "$1" = new ]; then
    sleep 2; "$bin/win" menu Safari Window "Move Tab to New Window" || die "could not move the Safari tab"
  fi
  place Safari "$3" "$4" "$5" "$6" "$7"
}

open_calculator() {
  open -a Calculator
  place Calculator Calculator 1010 260 230 408
}

"$bin/win" space left; sleep 1.5
open "maps://?ll=35.0116,135.7681&z=14&t=m"
maps=$(winid Maps Maps); sleep 3; "$bin/win" set "$maps" 150 70 780 560
open -a Preview "$scene/Sunflower.jpg"
photo=$(place Preview Sunflower 600 230 708 470)
"$bin/win" space right; sleep 1.5

mountain=$(open_page tab File:Fronalpstock_big.jpg Fronalpstock 300 70 900 600)
food=$(open_page new Category:Featured_pictures_of_food "of food" 140 120 600 480)
kyoto=$(open_page new Category:Featured_pictures_of_Kyoto "of Kyoto" 400 150 700 480)
open -a Weather
weather=$(place Weather "" 860 100 400 560)
calc=$(open_calculator)
open -a Clock
clock=$(place Clock "" 420 180 560 420)
"$bin/win" min "$kyoto" >/dev/null; "$bin/win" min "$clock" >/dev/null
sleep 6 # let Safari finish loading the pictures

order() { # raises the windows in turn, so the last one ends up in front
  for w in "$@"; do "$bin/win" raise "$w"; sleep 0.3; done
  sleep 0.7
}
# Front to back: the mountain, Weather, the food pictures, Calculator.
# Some apps, like a terminal that prints output, show themselves again.
home() { hide_others; order "$calc" "$food" "$weather" "$mountain"; }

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
  "$bin/drive" order:Safari,Weather,Safari,Calculator | grep order || die "wrong window order before $clip"
  case $clip in
    switch)
      rec switch 7 cmd+ wait:0.35 tab wait:0.9 tab wait:1.0 cmd- wait:0.8 front:Safari
      ;;
    minimize)
      rec minimize 12 cmd+ wait:0.35 tab wait:1.0 m wait:1.3 fn wait:0.7 fn wait:0.7 fn wait:0.9 esc wait:0.3 cmd- wait:0.5 front:Safari
      "$bin/win" unmin "$weather" >/dev/null; sleep 1
      ;;
    overview)
      rec overview 12 cmd+ wait:0.35 tab wait:1.1 s wait:1.3 tab wait:0.6 tab wait:0.6 tab wait:1.0 cmd- wait:1.6
      "$bin/win" space right; sleep 1.5
      ;;
    quit)
      # Quits Calculator, then closes the food window: Safari keeps the others.
      hide_others; order "$weather" "$food" "$calc" "$mountain"
      "$bin/drive" order:Safari,Calculator,Safari,Weather | grep order || die "wrong window order before quit"
      rec quit 10 cmd+ wait:0.35 tab wait:1.2 q wait:1.4 w wait:1.4 cmd- wait:0.8 gone:Calculator
      calc=$(open_calculator)
      food=$(open_page new Category:Featured_pictures_of_food "of food" 140 120 600 480)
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
