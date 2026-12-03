# Tether Starter (Fujifilm X-M5)

A minimal Mac app: find the camera over USB, fire the shutter, download each new shot,
show HDMI live view, and lay a reference image over it.

## 1. Run the USB test first (about an hour)

```bash
bash gphoto2-test.sh
```

It tells you which path works: full USB control, USB + HDMI live view, or neither.

## 2. Set up the Xcode project

1. Xcode → New Project → macOS → App. Name it `TetherStarter`, Interface: SwiftUI.
2. Delete the generated `ContentView.swift` and `TetherStarterApp.swift`.
3. Drag the three files from `TetherStarter/` into the project.
4. Target → **Signing & Capabilities** → remove **App Sandbox** (simplest for now).
5. Target → **Info** → add `Privacy - Camera Usage Description`
   (`NSCameraUsageDescription`): "Shows live view from the HDMI capture card."
6. If Xcode flags concurrency errors: Build Settings → **Swift Language Version → Swift 5**.
7. Deployment target: macOS 14 or later. Run (⌘R).

## 3. Camera settings

- Connection setting → **PC shoot mode: USB tether shooting, fixed** (not auto, so
  unplugging doesn't lose shots waiting to transfer).
- Shoot **RAW + JPEG** at first: the app shows the JPEG instantly.
- For live view: micro-HDMI → capture card → Mac. Pick the card under **Video source**.

## What it does

| Feature | How |
|---|---|
| Find camera, reconnect after unplug | `ICDeviceBrowser` |
| Fire shutter (button or ⌘K) | `requestTakePicture()`; greyed out if the camera doesn't allow it |
| Download new shots to `~/Pictures/Tether/<date>/` | `ICCameraFile.requestDownload` |
| Show last shot instantly | Embedded JPEG preview via ImageIO |
| Live view | Capture card through AVFoundation |
| Reference overlay | Drop or choose an image, set opacity |

## Known unknowns (that's what the test is for)

- Whether the X-M5 allows remote shutter through ImageCaptureCore. If the
  Capture button stays grey, press the camera's shutter: downloads still work.
- Whether HDMI stays live while USB tethered.
- USB live view isn't in this app yet. If `gphoto2-test.sh` passes step 3, the next
  step is porting that into Swift (via libgphoto2 or raw PTP commands).

This was written without compiling on a Mac. Expect a few small fixes in Xcode.
