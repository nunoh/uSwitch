"""Turns the recorded clips into the README GIFs, with the keys drawn on top.

usage: compose.py CLIPS_DIR PILL_TOOL OUT_DIR clip...

Each clip has CLIP.mov (the screen recording), CLIP.start (when the recording
started) and CLIP.log (when drive pressed each key). The key overlay follows
the log, so it stays in step with the video.
"""
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

clips_dir, pill, out_dir, *clips = sys.argv[1:]

# The recording starts a moment after screencapture launches.
LATENCY = 0.17
# Seconds of video to keep before the first key, and after the last.
LEAD = 0.5
TAIL = {"switch": 1.4, "minimize": 0.7, "overview": 1.8, "quit": 1.2, "jump": 1.2, "spaces": 1.6, "appearance": 1.6}
KEYS = {
    "switch": "⌘ ⇥",
    "overview": "⌘ ⇥ S",
    "minimize": "⌘ ⇥ M fn esc",
    "quit": "⌘ ⇥ W Q",
    "jump": "⌘ ⇥ 3",
    "spaces": "⌥ ⇥",
    "appearance": "⌘ ⇥ ,",
}
GLYPH = {"tab": "⇥", "esc": "esc", "fn": "fn", "comma": ","}
HELD = {"cmd+": "⌘", "opt+": "⌥"}
# The part of the 2880x1800 screen to keep: below the menu bar, above the Dock.
CROP = "2400:1500:240:62"


def compose(clip):
    start = float(open(f"{clips_dir}/{clip}.start").read()) + LATENCY
    events = []
    for line in open(f"{clips_dir}/{clip}.log"):
        t, step = line.split()[:2]
        if step in ("park", "order", "check", "overlay") or "=" in step:
            continue
        events.append((float(t) - start, step))
    begin = events[0][0] - LEAD
    events = [(t - begin, k) for t, k in events]
    end = events[-1][0] + TAIL[clip]

    # Spans of time, each with the keys that are down.
    spans = [(0, events[0][0], [])]
    held = []
    for i, (t, k) in enumerate(events):
        nxt = events[i + 1][0] if i + 1 < len(events) else end + 1
        if k in HELD:
            held = [HELD[k]]
            spans.append((t, nxt, held))
        elif k in ("cmd-", "opt-"):
            held = []
            spans.append((t, nxt, held))
        elif k == "click":  # the pointer shows the click; the keys stay as they are
            spans.append((t, nxt, held))
        else:  # a tapped key stays lit for a moment, so the eye can catch it
            stop = min(t + 0.35, nxt - 0.1)
            spans.append((t, stop, held + [GLYPH.get(k, k.upper())]))
            spans.append((stop, nxt, held))

    args = ["ffmpeg", "-v", "error", "-y", "-i", f"{clips_dir}/{clip}.mov"]
    graph = f"[0:v]fps=25,trim={begin:.3f}:{begin + end:.3f},setpts=PTS-STARTPTS,crop={CROP}[v0];"
    for i, (s, e, down) in enumerate(spans):
        png = f"{clips_dir}/pill-{clip}-{i}.png"
        subprocess.check_call([pill, png, KEYS[clip], " ".join(down)])
        args += ["-i", png]
        graph += f"[v{i}][{i + 1}:v]overlay=(W-w)/2:H-h-4:enable='gte(t,{s:.3f})*lt(t,{e:.3f})'[v{i + 1}];"
    graph += (
        f"[v{len(spans)}]scale=1440:-2:flags=lanczos,split[a][b];[a]palettegen=stats_mode=full[p];"
        "[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle"
    )
    subprocess.check_call(args + ["-filter_complex", graph, f"{out_dir}/{clip}.gif"])
    print(f"{out_dir}/{clip}.gif  {end:.1f}s")


with ThreadPoolExecutor() as pool:
    list(pool.map(compose, clips))
