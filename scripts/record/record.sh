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
# TextEdit, Clock, Preview and Maps), records each clip, and puts everything back.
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
all=(switch minimize overview jump spaces appearance quit)
wanted=("${@:-${all[@]}}")
apps=Safari,Weather,Calculator,TextEdit,Clock,Preview,Maps,uSwitch
scene_apps=(Safari Weather Calculator TextEdit Clock Preview Maps)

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
  "$bin/win" unhide "$work/hidden.txt"
  [ -n "${awake:-}" ] && kill "$awake"
}
trap restore EXIT
[ "${wanted[0]}" = scene ] && trap - EXIT # set up the scene and leave it, to debug

caffeinate -dis & awake=$!

# --- The scene ----------------------------------------------------------------
# Space A (the current one): two Safari windows, Weather and Calculator, plus a
# minimized TextEdit note and Clock for the strip under the thumbnails.
# Weather opens on your current location.
# Space B (on the left): Maps and a photo in Preview.
# No app has windows on both Spaces, or the overview leaves out its windows on
# the other Space.

cat >"$scene/note.html" <<'NOTE'
<h2>Weekend plans</h2>
<ul><li>Pick up the bike from the shop</li><li>Book a table for Saturday dinner</li>
<li>Groceries: coffee, oranges, bread, eggs</li><li>Call the plumber about the kitchen tap</li></ul>
NOTE
textutil -convert rtf -output "$scene/Weekend plans.rtf" "$scene/note.html"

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

github=$(open_page tab https://github.com/nunoh/uSwitch nunoh/uSwitch 300 70 900 600)
wiki=$(open_page new https://en.wikipedia.org/wiki/Coffee Coffee 140 120 640 500)
open -a Weather
weather=$(place Weather "" 840 100 440 560)
calc=$(open_calculator)
open -a TextEdit "$scene/Weekend plans.rtf"
note=$(place TextEdit "Weekend plans" 420 180 560 420)
open -a Clock
clock=$(place Clock "" 420 180 560 420)
"$bin/win" min "$note" >/dev/null; "$bin/win" min "$clock" >/dev/null
sleep 6 # let Safari finish loading the pages

order() { # raises the windows in turn, so the last one ends up in front
  for w in "$@"; do "$bin/win" raise "$w"; sleep 0.3; done
  sleep 0.7
}
# Front to back: GitHub, Wikipedia, Weather, Calculator. Raising one Safari
# window brings the other one forward too, so they stay together.
# Some apps, like a terminal that prints output, show themselves again.
home() { hide_others; order "$calc" "$weather" "$wiki" "$github"; }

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
  "$bin/drive" order:Safari,Safari,Weather,Calculator | grep order || die "wrong window order before $clip"
  case $clip in
    switch)
      rec switch 7 cmd+ wait:0.35 tab wait:0.9 tab wait:1.0 cmd- wait:0.8 front:Weather
      ;;
    minimize)
      rec minimize 12 cmd+ wait:0.35 tab wait:1.0 m wait:1.3 fn wait:0.7 fn wait:0.7 fn wait:0.9 esc wait:0.3 cmd- wait:0.5 front:Safari
      "$bin/win" unmin "$wiki" >/dev/null; sleep 1
      ;;
    overview)
      rec overview 12 cmd+ wait:0.35 tab wait:1.1 s wait:1.3 tab wait:0.6 tab wait:0.6 tab wait:1.0 cmd- wait:1.6
      "$bin/win" space right; sleep 1.5
      ;;
    spaces)
      rec spaces 10 opt+ wait:0.35 tab wait:0.9 tab wait:0.9 tab wait:1.1 opt- wait:1.4
      "$bin/win" space right; sleep 1.5
      ;;
    appearance)
      # Opens Settings from the switcher, then tries the thumbnail sizes in the
      # live preview and ends on the size it started with.
      open_settings() { "$bin/drive" park cmd+ wait:0.35 tab wait:0.6 comma wait:0.4 cmd- wait:1.2 >/dev/null; winid uSwitch "uSwitch Settings"; }
      at() { "$bin/win" find uSwitch "$1" || die "no $1 in Settings"; }
      size=$(defaults read com.nh.uswitch tileSize 2>/dev/null || echo medium)
      size="$(tr '[:lower:]' '[:upper:]' <<<"${size:0:1}")${size:1}"
      sw=$(open_settings) || exit 1
      # Each size moves the buttons below the preview, so this walks the same
      # clicks the clip makes and measures each button just before its click.
      tab_xy=$(at Appearance); "$bin/drive" click:"$tab_xy" wait:1 >/dev/null
      large=$(at Large); "$bin/drive" click:"$large" wait:1 >/dev/null
      small=$(at Small); "$bin/drive" click:"$small" wait:1 >/dev/null
      start=$(at "$size"); "$bin/drive" click:"$start" wait:1 >/dev/null
      "$bin/drive" click:"$(at General)" wait:0.5 >/dev/null
      "$bin/win" close "$sw"; sleep 1
      home
      rec appearance 14 cmd+ wait:0.35 tab wait:0.8 comma wait:0.4 cmd- wait:1.2 click:"$tab_xy" wait:1.2 \
        click:"$large" wait:1.4 click:"$small" wait:1.4 click:"$start" wait:1.2
      "$bin/win" close "$(winid uSwitch "uSwitch Settings")"; sleep 1
      ;;
    quit)
      # Closes the Wikipedia window (Safari keeps GitHub), then quits Calculator.
      rec quit 11 cmd+ wait:0.35 tab wait:1.1 w wait:1.3 tab wait:1.0 q wait:1.4 cmd- wait:0.8 gone:Calculator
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
