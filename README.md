# catch me in the air

A native Apple TV app. It lists the video files in a debrid service account and plays them. Dolby Vision and HDR10 files play as they are. It is built on [AetherEngine](https://github.com/superuser404notfound/AetherEngine).

It does not search for films and it adds nothing to the account. It plays only what is already there.

## what it needs

- A Mac with Xcode 27 (tvOS SDK 27). The engine needs Swift 6.4 and Xcode 27.0.
- An Apple TV on tvOS 18 or later. Dolby Vision and HDR10 marks need a TV that shows them.
- A free Apple ID in Xcode, for signing. A free signing lasts 7 days; build again to renew it.
- An account at a debrid service. The app is written against the Real-Debrid API. It signs in with Real-Debrid's device code: the TV shows a code, you type it at `real-debrid.com/device`.

## how to run it

```sh
git clone https://github.com/fluffyorangutan/catch-me-in-the-air.git
cd catch-me-in-the-air
open app/catchmeintheair.xcodeproj
```

1. In Xcode, pick the scheme `catchmeintheair`.
2. In Signing & Capabilities, set your own team. Xcode writes it into `project.pbxproj`; do not commit that line.
3. Pair the Apple TV in Xcode's device window (`+` › Pair Nearby Device), pick it as the run target, and run.

From the command line:

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild test -project app/catchmeintheair.xcodeproj -scheme catchmeintheair \
  -destination 'platform=tvOS Simulator,name=<an Apple TV simulator>' \
  -derivedDataPath /tmp/catchmeintheair-build
```

List the simulator names with `xcrun simctl list devices`.

A Debug build takes `-testURL <url>` as a launch argument and plays that one link with no sign-in.

## what is in it

| path | holds |
|---|---|
| `app/` | the Xcode project, the app, the Real-Debrid client, the tests |
| `LICENSES/` | every licence text; bundled into the app and shown from its `credits` screen |
| `VERSION` | the release stamp; bundled into the app and shown as the last line of its `credits` screen |
| `CREDITS.md` | who made what, with licences and links |
| `CLAUDE.md` · `DECISIONS.md` · `briefs/` · `reference/` | the project's own record |

## licence

- The code: MIT. See [LICENSE](LICENSE).
- The words (this README, the record files, `briefs/`, `reference/`): CC BY 4.0. See [LICENSES/CC-BY-4.0.txt](LICENSES/CC-BY-4.0.txt).
- The libraries keep their own licences: see [CREDITS.md](CREDITS.md). AetherEngine is LGPL-3.0 with an App Store / DRM exception; FFmpeg is LGPL-2.1 and ships as dynamic frameworks.

Real-Debrid's terms allow one account holder only and no use from a server.
