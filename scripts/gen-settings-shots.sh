#!/bin/bash
# Regenerates the Settings screenshots in docs/media from the app's own
# SettingsView. The GIFs there are real screen recordings. Needs Xcode.
set -euo pipefail
cd "$(dirname "$0")/.."

src=Sources/uswitch
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# The settings preview draws the user's wallpaper. Use its fallback instead.
sed 's/NSWorkspace.shared.desktopImageURL(for: screen)/Optional<URL>.none/' \
  "$src/SettingsPreview.swift" > "$work/SettingsPreview.swift"
if grep -q desktopImageURL "$work/SettingsPreview.swift"; then
  echo "error: SettingsPreview.swift still reads the wallpaper" >&2
  exit 1
fi
cp scripts/gen-settings-shots.swift "$work/main.swift"

swiftc -swift-version 5 -target arm64-apple-macosx13.0 -suppress-warnings \
  -o "$work/shots" "$work/main.swift" "$work/SettingsPreview.swift" \
  "$src"/{Capture,Overlay,Settings,SettingsWindow,Spaces,ThumbnailCache,Windows}.swift
"$work/shots" "$work"
cp "$work"/settings-*.png docs/media/
