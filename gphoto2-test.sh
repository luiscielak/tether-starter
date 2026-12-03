#!/bin/bash
# Tests whether the X-M5 can be controlled over USB without Fujifilm's app.
# Camera: set connection to USB tether shooting (fixed), then plug in by USB-C.
# Needs Homebrew. Run: bash gphoto2-test.sh

set -u
command -v gphoto2 >/dev/null || brew install gphoto2

OUT="$HOME/Pictures/Tether/gphoto2-test"
mkdir -p "$OUT" && cd "$OUT" || exit 1

# macOS grabs cameras for Photos/Image Capture; release it.
killall ptpcamerad 2>/dev/null

step() { echo; echo "== $1"; }
result() { if [ "$1" -eq 0 ]; then echo "PASS"; else echo "FAIL"; fi; }

step "1. Detect camera"
gphoto2 --auto-detect
gphoto2 --summary >/dev/null 2>&1; R1=$?; result $R1

step "2. Shoot and download"
killall ptpcamerad 2>/dev/null
gphoto2 --capture-image-and-download --filename "shot-%H%M%S.%C"; R2=$?; result $R2

step "3. Live view frame"
killall ptpcamerad 2>/dev/null
gphoto2 --capture-preview --filename "preview.jpg" --force-overwrite; R3=$?; result $R3

echo
echo "Files are in: $OUT"
open "$OUT"
echo
if [ $R1 -eq 0 ] && [ $R2 -eq 0 ] && [ $R3 -eq 0 ]; then
  echo "All passed: full USB control works. One-cable path is open."
elif [ $R1 -eq 0 ] && [ $R2 -eq 0 ]; then
  echo "Shutter + download work, live view doesn't: use HDMI for live view."
else
  echo "USB control didn't work: try the Swift app's ImageCaptureCore path, then HDMI."
fi
