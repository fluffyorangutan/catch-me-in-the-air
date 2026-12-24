# watch us glow

A native Apple TV app. It lists the video files in a debrid service account and plays them. Dolby Vision and HDR10 files play as they are. It is built on [AetherEngine](https://github.com/superuser404notfound/AetherEngine).

It does not search for films and it adds nothing to the account. It plays only what is already there.

## what it needs

- A Mac with Xcode 27 (tvOS SDK 27). The engine needs Swift 6.4 and Xcode 27.0.
- An Apple TV on tvOS 18 or later. Dolby Vision and HDR10 marks need a TV that shows them.
- A free Apple ID in Xcode, for signing. A free signing lasts 7 days; build again to renew it, or let the Mac do it (see below).
- An account at a debrid service. The app is written against the Real-Debrid API. It signs in with Real-Debrid's device code: the TV shows a code, you type it at `real-debrid.com/device`.

## how to run it

```sh
git clone https://github.com/fluffyorangutan/catch-me-in-the-air.git
cd catch-me-in-the-air
open app/watchusglow.xcodeproj
```

1. In Xcode, pick the scheme `watchusglow`.
2. In Signing & Capabilities, set your own team. Xcode writes it into `project.pbxproj`; do not commit that line. If Xcode says the bundle id `local.ipodtouch` is not available, set your own id there, and the same id in `BUNDLE_ID` in `tools/renew.sh`.
3. Pair the Apple TV in Xcode's device window (`+` › Pair Nearby Device), pick it as the run target, and run.

From the command line:

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild test -project app/watchusglow.xcodeproj -scheme watchusglow \
  -destination 'platform=tvOS Simulator,name=<an Apple TV simulator>' \
  -derivedDataPath /tmp/watchusglow-build
```

List the simulator names with `xcrun simctl list devices`.

A Debug build takes `-testURL <url>` as a launch argument and plays that one link with no sign-in.

## how to keep it on the TV

A free signing ends after 7 days, and then the app does not open. Two scripts renew it from the Mac. Run the app once from Xcode first, so that the team is set and the TV is paired.

```sh
tools/renew.sh --force   # build and install now
tools/timer.sh on        # renew by itself from now on
tools/timer.sh status    # the timer and its last log lines
tools/timer.sh off       # stop it
```

- The timer is a launchd agent of your user. It runs at login and every 6 hours, and installs only when 3 days or less are left. The first run installs at once, unless `renew.sh` has installed before.
- The Mac must be on, and on the same network as the TV, at least once in those 3 days.
- `timer.sh on` copies the project to `~/Library/Application Support/watchusglow-renew` and builds from that copy. After a code change, run it again.
- To get a new signing, `renew.sh` deletes this app's own signing profile from Xcode's folder when 3 days or less are left.
- An install can close the app while a film plays.

## what is in it

| path | holds |
|---|---|
| `app/` | the Xcode project, the app, the Real-Debrid client, the tests |
| `tools/` | `renew.sh` installs the app on the TV; `timer.sh` runs it on a timer |
| `LICENSES/` | every licence text; bundled into the app and shown from its `credits` screen |
| `VERSION` | the release stamp; bundled into the app and shown as the last line of its `credits` screen |
| `CREDITS.md` | who made what, with licences and links |
| `CLAUDE.md` · `DECISIONS.md` · `briefs/` · `reference/` | the project's own record |

## licence

- The code: MIT. See [LICENSE](LICENSE).
- The words (this README, the record files, `briefs/`, `reference/`): CC BY 4.0. See [LICENSES/CC-BY-4.0.txt](LICENSES/CC-BY-4.0.txt).
- The libraries keep their own licences: see [CREDITS.md](CREDITS.md). AetherEngine is LGPL-3.0 with an App Store / DRM exception; FFmpeg is LGPL-2.1 and ships as dynamic frameworks.

Real-Debrid's terms allow one account holder only and no use from a server.
