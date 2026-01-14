#!/bin/bash

# Monitors the OS X logs to see if a camera has been turned on.
# Based on the camera status turn a Hue light on or off
# Controls Hue via hue_1.2.1.sh (CLI compatibility mode) or an alternative Hue script.

set -euo pipefail
IFS=$'\n\t'

# global variables / configuration
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# You can override any of these via env vars, e.g.:
#   HUE_LIGHT_ID=28 HUE_LIGHT_TYPE=light CLEANUP_TURN_OFF=false bash camera_watch.sh
LOG_BIN="${LOG_BIN:-/usr/bin/log}"
# Prefer the newer Hue script by default; can be overridden via $HUE_SCRIPT.
HUE_SCRIPT="${HUE_SCRIPT:-${SCRIPT_DIR}/hue_1.2.1.sh}"
HUE_LIGHT_TYPE="${HUE_LIGHT_TYPE:-light}"
HUE_LIGHT_ID="${HUE_LIGHT_ID:-1}"
LOG_LEVEL="${LOG_LEVEL:-info}"
CLEANUP_TURN_OFF="${CLEANUP_TURN_OFF:-true}"

# State tracking
CAMERA_ACTIVE=0 # 0 inactive, 1 active

log_msg() {
  # log to stderr so stdout can be piped/redirected cleanly
  printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >&2
}

hue_state() {
  local state="$1" # on|off
  /bin/bash "$HUE_SCRIPT" "$HUE_LIGHT_TYPE" "$HUE_LIGHT_ID" state "$state" >/dev/null
}

cleanup() {
  # Prevent double-cleanup (Ctrl+C triggers INT trap + EXIT trap).
  if [[ "${CLEANUP_RAN:-0}" == "1" ]]; then
    return 0
  fi
  CLEANUP_RAN=1

  # Best-effort cleanup: if you stop the script, optionally turn the light off.
  if [[ "${CLEANUP_TURN_OFF}" == "true" ]]; then
    log_msg "Stopping; turning Hue light OFF (CLEANUP_TURN_OFF=true)"
    # If Hue config isn't set (common when running without sourcing env),
    # don't spam errors on exit—just skip.
    if [[ -z "${HUE_BRIDGE:-}" || -z "${HUE_API_HASH:-}" ]]; then
      log_msg "Hue config missing (set HUE_BRIDGE and HUE_API_HASH); skipping light OFF"
      return 0
    fi

    hue_state off || true
  fi
}

# On Ctrl+C / termination, exit; EXIT trap will run cleanup once.
trap 'exit 0' INT TERM
# On any normal exit path, also run cleanup.
trap cleanup EXIT

if [[ -t 1 ]]; then
  clear
fi

log_msg "Monitoring camera access..."

if [[ ! -x "$LOG_BIN" ]]; then
  log_msg "ERROR: unified logging tool not found at $LOG_BIN"
  exit 1
fi

if [[ ! -f "$HUE_SCRIPT" ]]; then
  log_msg "ERROR: Hue script not found at $HUE_SCRIPT"
  exit 1
fi

# Validate Hue config early (fast fail)
if ! [[ "$HUE_LIGHT_ID" =~ ^[0-9]+$ ]]; then
  log_msg "ERROR: HUE_LIGHT_ID must be numeric, got: $HUE_LIGHT_ID"
  exit 1
fi

while IFS= read -r line; do
  # `log stream` prints a header that includes the predicate string, which itself
  # contains "kUVCExtensionEventStartStream/StopStream". If we don't skip it,
  # we can get a false positive and turn the light on immediately at startup.
  case "$line" in
    "Filtering the log data using "*|Timestamp*|"") continue ;;
  esac

  if [[ "$line" == *"kUVCExtensionEventStartStream"* ]]; then
    if [[ "$CAMERA_ACTIVE" -eq 0 ]]; then
      CAMERA_ACTIVE=1
      hue_state on
      log_msg "Camera detected -> Hue light ON"
    fi
  elif [[ "$line" == *"kUVCExtensionEventStopStream"* ]]; then
    if [[ "$CAMERA_ACTIVE" -eq 1 ]]; then
      CAMERA_ACTIVE=0
      hue_state off
      log_msg "Camera inactive -> Hue light OFF"
    fi
  fi
done < <(
  "$LOG_BIN" stream --style syslog --level "$LOG_LEVEL" \
    --predicate 'process == "UVCAssistant" AND (composedMessage CONTAINS "Post event kUVCExtensionEventStartStream" OR composedMessage CONTAINS "Post event kUVCExtensionEventStopStream")'
)
