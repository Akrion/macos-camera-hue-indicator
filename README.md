# macOS camera → Hue light watcher

## Prerequisites

```shell
brew install jq # Used by hue.sh (legacy) / hue_1.2.1.sh (optional parts)
```

- Make sure you have `hue_1.2.1.sh` in the same folder as the main script (default)
- You must provide your Hue Bridge config via env vars (see below)

## Run

```shell
cd hue_camera_watch
source ./env.local  # optional; see env.example
./camera_watch.sh
```

```shell
./hue_1.2.1.sh # supports "light <id> state <on|off>" for camera_watch
```

[Hue bash script upstream](https://github.com/hvanderlaan/philips-hue)

## Hue Bridge configuration (IMPORTANT)

Do **not** commit your Hue API username/token to GitHub.

Create a local env file (ignored by git):

```shell
cp env.example env.local
$EDITOR env.local
```

Then load it before running:

```shell
source ./env.local
```

Minimum required values:

- `HUE_BRIDGE`
- `HUE_API_HASH`

## Which files are “used”?

- `camera_watch.sh` is the **main watcher** referenced in this README (the one you should run).
- `hue_1.2.1.sh` is the **default dependency** used by the watcher to control the Hue bridge.
- `hue.sh` is a **legacy alternative** (kept for reference).
- `zoom_hue_watch_simple.sh`, `zoom_hue_watch_updated.sh`, `zoom_hue_watch_robust.sh` are **alternative/experimental variants** and are not referenced by any other files in this repo.

## Notes (why camera on/off can “stop working”)

- `camera_watch.sh` relies on macOS unified logging events `kUVCExtensionEventStartStream` / `kUVCExtensionEventStopStream`.
- On newer macOS versions, `log stream` defaults to **`--level default`** and may not emit these camera events unless you include **info-level** logs.
- If you try `log stream ...` interactively in zsh, be aware `log` is also a zsh builtin; the script now calls **`/usr/bin/log`** explicitly.
- Ctrl+C stops the watcher script. It **cannot** turn off your camera (Zoom/macOS controls that). If `CLEANUP_TURN_OFF=true`, it will turn the **Hue light off** on exit.

## Configuration overrides

You can override defaults without editing the script:

```shell
HUE_LIGHT_TYPE=light HUE_LIGHT_ID=1 CLEANUP_TURN_OFF=false ./camera_watch.sh
```

Available env vars:

- `HUE_LIGHT_TYPE` (default: `light`)
- `HUE_LIGHT_ID` (default: `28` in script; recommended to override)
- `LOG_LEVEL` (default: `info`)
- `CLEANUP_TURN_OFF` (default: `true`)
- `HUE_SCRIPT` (default: `.../hue_camera_watch/hue_1.2.1.sh`)
- `LOG_BIN` (default: `/usr/bin/log`)
