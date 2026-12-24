#!/bin/bash
# Records the README clips in docs/media with the running uSwitch (or the
# installed one, if none runs).
#
# It takes over the screen for a few minutes: do not touch the keyboard or
# the mouse while it runs. It needs a 1440x900 point display, two Spaces with
# the current one on the right, and Accessibility and Screen Recording
# permission for the terminal. Turn on Do Not Disturb first.
#
# It hides your other apps, opens a demo scene (Safari, Calculator, Clock,
# Preview and Maps), records each clip, and puts everything back.
#
#   scripts/record/record.sh            # all clips
#   scripts/record/record.sh jump quit  # only these clips (quit goes last)
#   scripts/record/record.sh scene      # set up the scene and leave it
#
# Before the first run, open Maps once by hand: its first launch asks for your
# location.
set -euo pipefail
cd "$(dirname "$0")/../.."
here=$PWD/scripts/record
work=${RECORD_WORK:-$(mktemp -d -t uswitch-record)}
bin=$work/bin scene=$work/scene clips=$work/clips
mkdir -p "$bin" "$scene" "$clips"
all=(switch minimize overview jump quit)
wanted=("${@:-${all[@]}}")
apps=Safari,Calculator,Clock,Preview,Maps
scene_apps=(Safari Calculator Clock Preview Maps)

say() { printf '\033[1m==> %s\033[0m\n' "$*"; }
die() { echo "error: $*" >&2; exit 1; }

for i in "${!wanted[@]}"; do # quit changes the scene, so nothing can follow it
  [ "${wanted[$i]}" = quit ] && [ "$i" -ne $((${#wanted[@]} - 1)) ] && die "quit must be the last clip"
done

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
  [ -n "${server:-}" ] && kill "$server"
  "$bin/win" unhide "$work/hidden.txt"
  [ -n "${awake:-}" ] && kill "$awake"
}
trap restore EXIT
[ "${wanted[0]}" = scene ] && trap - EXIT # set up the scene and leave it, to debug

caffeinate -dis & awake=$!

# --- The scene ----------------------------------------------------------------
# Space A (the current one): three Safari windows and Calculator, plus a
# minimized Safari window and Clock for the strip under the thumbnails.
# Space B (on the left): Maps and a photo in Preview.
# No app has windows on both Spaces, or the overview leaves out its windows on
# the other Space.

# Free photos from Wikimedia Commons. Each one fills a Safari window, in a
# local page that gives the window a short title. Safari will not open files
# from a script, so a local server serves the pages.
port=8765
python3 -m http.server -d "$scene" -b 127.0.0.1 "$port" >/dev/null 2>&1 & server=$!
photo() { # name title commons-file -> page URL
  printf '<!doctype html><title>%s</title><style>html,body{margin:0;height:100%%;background:#111}img{width:100%%;height:100%%;object-fit:cover;display:block}</style><img src="https://commons.wikimedia.org/wiki/Special:FilePath/%s?width=1600">\n' \
    "$2" "$3" >"$scene/$1.html"
  echo "http://127.0.0.1:$port/$1.html"
}
mountain_url=$(photo mountain "The Alps" Fronalpstock_big.jpg)
food_url=$(photo food "Beetroots" Beetroots_in_a_basket.jpg)
talismans_url=$(photo talismans "Kukuri-zaru, Kyoto" Multi-coloured_kukuri-zaru_talismans_at_Kongoji_Yasaka_K%C5%8Dshin-d%C5%8D_temple%2C_Kyoto%2C_Japan.jpg)
kyoto_url=$(photo kyoto "Kinkaku-ji, Kyoto" Water_reflection_of_Kinkaku-ji_Temple_a_sunny_day%2C_Kyoto%2C_Japan.jpg)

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

# "new" opens the page in a window of its own; "tab" lets Safari choose.
open_page() { # tab|new url title x y w h
  if [ "$1" = new ]; then
    osascript -e "tell application \"Safari\" to make new document with properties {URL:\"$2\"}" >/dev/null
  else
    open -a Safari "$2"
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

mountain=$(open_page tab "$mountain_url" "The Alps" 300 70 900 560)
food=$(open_page new "$food_url" Beetroots 140 120 600 480)
kyoto=$(open_page new "$kyoto_url" Kinkaku-ji 400 150 700 480)
talismans=$(open_page new "$talismans_url" Kukuri-zaru 800 110 520 390)
calc=$(open_calculator)
open -a Clock
clock=$(place Clock "" 420 180 560 420)
"$bin/win" min "$kyoto" >/dev/null; "$bin/win" min "$clock" >/dev/null
sleep 6 # let Safari finish loading the pictures

order() { # raises the windows in turn, so the last one ends up in front
  for w in "$@"; do "$bin/win" raise "$w"; sleep 0.3; done
  sleep 0.7
}
# Front to back: the mountain, the talismans, the beetroots, Calculator.
# Some apps, like a terminal that prints output, show themselves again.
home() { hide_others; order "$calc" "$food" "$talismans" "$mountain"; }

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
  "$bin/drive" order:Safari,Safari,Safari,Calculator | grep order || die "wrong window order before $clip"
  case $clip in
    switch)
      rec switch 7 cmd+ wait:0.35 tab wait:0.9 tab wait:1.0 cmd- wait:0.8 front:Safari
      ;;
    minimize)
      rec minimize 12 cmd+ wait:0.35 tab wait:1.0 m wait:1.3 fn wait:0.7 fn wait:0.7 fn wait:0.9 esc wait:0.3 cmd- wait:0.5 front:Safari
      "$bin/win" unmin "$talismans" >/dev/null; sleep 1
      ;;
    overview)
      rec overview 12 cmd+ wait:0.35 tab wait:1.1 s wait:1.3 tab wait:0.6 tab wait:0.6 tab wait:1.0 cmd- wait:1.6
      "$bin/win" space right; sleep 1.5
      ;;
    quit)
      # Calculator is the last tile. Quitting it selects the beetroots window,
      # which then closes: Safari keeps its other windows.
      rec quit 11 cmd+ wait:0.35 tab wait:0.6 tab wait:0.6 tab wait:1.2 q wait:1.4 w wait:1.4 cmd- wait:0.8 gone:Calculator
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
