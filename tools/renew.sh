#!/bin/zsh
# renew.sh · build, sign and install the app on the Apple TV.
# Free Apple ID signing ends after 7 days. A new signing starts when 3 days or less are left.
#
# use:  tools/renew.sh            install when the signing has less than MIN_DAYS left
#       tools/renew.sh --force    install now
#
# The Mac and the Apple TV must be on the same network. The TV must be paired in Xcode.
# No team id, device id or name is written in this file. All are read at run time.

set -u
# xcode-select can point at the Command Line Tools. Use the full Xcode when it is there.
[[ -d /Applications/Xcode.app/Contents/Developer ]] && export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer

BUNDLE_ID="local.ipodtouch"
SCHEME="watchusglow"
MIN_DAYS=3
REPO="${0:A:h:h}"
PROJECT="$REPO/app/watchusglow.xcodeproj"
WORK="$HOME/Library/Caches/watchusglow-renew"
DERIVED="$WORK/derived"
STAMP="$WORK/ends"
LOG="$HOME/Library/Logs/watchusglow-renew.log"
PROFILES="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"

mkdir -p "$WORK" "${LOG:h}"
say() { print -r -- "$(date '+%Y-%m-%d %H:%M:%S') $*" | tee -a "$LOG"; }
fail() { say "FAILED · $*"; exit 1; }
# End date of a decoded profile, in seconds. Empty when it cannot be read.
ends_of() {
  local r; r=$(plutil -extract ExpirationDate raw -o - "$1" 2>/dev/null) || return 1
  date -ju -f '%Y-%m-%dT%H:%M:%SZ' "$r" +%s 2>/dev/null
}
# Run a command, and stop it after 30 minutes.
limited() {
  "$@" & local pid=$!
  ( sleep 1800; kill $pid 2>/dev/null ) & local dog=$!
  wait $pid; local rc=$?
  kill $dog 2>/dev/null
  return $rc
}

# One run at a time.
LOCK="$WORK/lock"
if ! mkdir "$LOCK" 2>/dev/null; then
  # The lock holds the id of its run. A lock of a dead run is taken over.
  owner=$(cat "$LOCK/pid" 2>/dev/null)
  if [[ -n "$owner" ]] && kill -0 "$owner" 2>/dev/null; then
    say "busy · another run is on"
    [[ "${1:-}" == "--force" ]] && exit 1
    exit 0
  fi
  print -r -- $$ > "$LOCK/pid"
else
  print -r -- $$ > "$LOCK/pid"
fi
trap '[[ "$(cat "$LOCK/pid" 2>/dev/null)" == "$$" ]] && { rm -f "$LOCK/pid"; rmdir "$LOCK" 2>/dev/null }' EXIT

FORCE=0
[[ "${1:-}" == "--force" ]] && FORCE=1

# Skip when the install on the TV still has enough days.
now=$(date +%s)
if (( ! FORCE )) && [[ -f "$STAMP" ]]; then
  ends=$(<"$STAMP")
  left=$(( (ends - now) / 86400 ))
  if (( ends - now > MIN_DAYS * 86400 )); then
    say "skip · $left days left"
    exit 0
  fi
fi

# Find the Apple TV: a physical tvOS device, paired and reachable first.
DEVJSON="$WORK/devices.json"
xcrun devicectl list devices --json-output "$DEVJSON" >/dev/null 2>&1 || fail "devicectl list"
read -r UDID STATE <<<"$(/usr/bin/python3 -I - "$DEVJSON" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
found = []
for dev in d.get("result", {}).get("devices", []):
    hw = dev.get("hardwareProperties", {})
    if hw.get("platform") == "tvOS" and hw.get("reality") == "physical":
        cp = dev.get("connectionProperties", {})
        state = "paired" if cp.get("pairingState") == "paired" else "unpaired"
        tunnel = cp.get("tunnelState", "unknown")
        rank = (state != "paired", tunnel == "unavailable")
        found.append((rank, hw.get("udid", ""), state + "/" + tunnel))
if found:
    best = min(found, key=lambda x: x[0])
    print(best[1], best[2])
PY
)"
[[ -n "${UDID:-}" ]] || fail "no Apple TV in the device list"
[[ "$STATE" == paired/* ]] || fail "Apple TV not paired ($STATE)"
[[ "$STATE" == */unavailable ]] && fail "Apple TV not reachable ($STATE)"

# Xcode keeps a signing profile for its full 7 days. A profile with few days left
# is removed here, so that Xcode asks Apple for a new one.
if [[ -d "$PROFILES" ]]; then
  for f in "$PROFILES"/*(N.); do
    plist="$WORK/profile.plist"
    security cms -D -i "$f" > "$plist" 2>/dev/null || continue
    appid=$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:application-identifier' "$plist" 2>/dev/null)
    [[ "$appid" == *".$BUNDLE_ID" ]] || continue
    pend_s=$(ends_of "$plist")
    [[ -n "$pend_s" ]] || continue
    if (( pend_s - now <= MIN_DAYS * 86400 )); then rm -f "$f"; fi
  done
  rm -f "$WORK/profile.plist"
fi

say "build · start"
limited xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Debug \
  -destination "platform=tvOS,id=$UDID" -derivedDataPath "$DERIVED" \
  -allowProvisioningUpdates build > "$WORK/build.log" 2>&1 \
  || fail "build · see $WORK/build.log"

APP="$DERIVED/Build/Products/Debug-appletvos/watchusglow.app"
[[ -d "$APP" ]] || fail "no app at $APP"

# Read the end date of the signing from the built app.
plist="$WORK/embedded.plist"
security cms -D -i "$APP/embedded.mobileprovision" > "$plist" 2>/dev/null || fail "no profile in the app"
pend_s=$(ends_of "$plist")
rm -f "$plist"
[[ -n "$pend_s" ]] || fail "profile date"
(( pend_s > now )) || fail "the profile in the app is already ended"
# Apple gave the old profile back: the TV has this one already. No install, no loop.
if (( ! FORCE )) && [[ -f "$STAMP" && "$(<"$STAMP")" == "$pend_s" ]]; then
  say "not fresh · same profile, ends $(date -r "$pend_s" '+%Y-%m-%d %H:%M')"
  exit 1
fi

limited xcrun devicectl device install app --device "$UDID" "$APP" > "$WORK/install.log" 2>&1 \
  || fail "install · see $WORK/install.log"

print -r -- "$pend_s" > "$STAMP"
say "installed · ends $(date -r "$pend_s" '+%Y-%m-%d %H:%M')"
