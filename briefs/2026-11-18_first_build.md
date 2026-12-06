# brief · first build · 18 nov 2026

For one Opus build session. Read [CLAUDE.md](../CLAUDE.md) first. Facts with sources: [reference/research_2026-11-12.md](../reference/research_2026-11-12.md).

## the goal

**One video file from a debrid service account (Real-Debrid API) plays on an Apple TV, and the TV shows the Dolby Vision mark.** Nothing else counts as done.

## the platform

| fact | value |
|---|---|
| engine | AetherEngine, by Swift Package Manager, `from: "7.63.0"` (D-06) |
| engine minimum | tvOS 18 · Xcode 27.0 · Swift 6.4 |
| signing | free Apple ID, automatic signing (D-08). The app stops after 7 days; a reinstall renews it. |
| name | ipod touch (D-07) |
| Xcode | 27.2 · tvOS SDK 27.2. Use `DEVELOPER_DIR`, see CLAUDE.md. |
| bundle id | owed · |

## before any code

1. `xcodebuild -version` must answer. If it does not, stop. Xcode must be installed first.
2. `df -h /System/Volumes/Data`. Under 10 GB free: stop and say so.
3. Read the engine's own pages on the web: `docs/guide.md` · `docs/api.md` · `docs/installation.md` · `docs/licensing.md`.

## what to build

A tvOS app, SwiftUI, in `app/`. Three screens. No design work; system focus and plain lists. Nevil designs the screens later.

| screen | holds |
|---|---|
| sign-in | the Real-Debrid user code · the address `real-debrid.com/device` · nothing else |
| files | the list from `GET /downloads`: file name · size · date |
| player | `AetherPlayerSurface` · play and pause · seek · the format mark from `$videoFormat` |

**No words on screens.** Names, data, labels, buttons only. A failure is a mark or a one-word status, never a sentence.

## real-debrid

- Device code flow at `https://api.real-debrid.com/oauth/v2/`, public client id `X245A4XAIBGVM`, `new_credentials=yes`. Poll at the `interval` in the answer. Use the `expires_in` in the answer.
- Store the client id, client secret, access token and refresh token in the Keychain. Never in a file, never in git, never in a log.
- First list: `GET /rest/1.0/downloads`. Each row has `download`, a direct HTTPS link. Play it with `player.load(url:)`.
- Second, if time: `GET /torrents` (status `downloaded`) → `GET /torrents/info/{id}` → `POST /unrestrict/link` → `download`.
- Stay far under 250 requests each minute. On HTTP 429, wait.
- No relay server. No search. No add.

## engine rules, from its guide

- One `AetherEngine()` for the life of the app.
- `load` starts play on its own. Do not call `play()` after a normal load.
- Leave `displayCriteriaOwner` at `.engine`. Pass `matchContentEnabled` in `LoadOptions`.
- Hold the spinner while `isAwaitingDisplaySwitch` is true.
- Lift the cover on `hasFirstFrameReadyForDisplay`.
- Sort errors by `errorInfo?.kind`.
- Pick audio and subtitle language at load. A later switch costs a reload.
- On most routes the app draws the subtitle cues from `$subtitleCues`. First build: text cues only.
- All optional traits stay off. They carry patent warnings.
- A SwiftUI `Menu` blinks on tvOS 26. Use `UIButton.menu` if a menu is needed.

## licence work, same session

- Embed the FFmpeg frameworks as dynamic frameworks in `Frameworks/`.
- Copy each licence text into `LICENSES/`: FFmpeg · dav1d · zimg · libzvbi · libdovi · Anime4K, from the versions the build pulled.
- Fill [CREDITS.md](../CREDITS.md) with the exact engine tag and each library version.
- A `credits` row in the app opens the list: names, licences, links.

## the tests

| test | how |
|---|---|
| build | `xcodebuild` for the tvOS simulator. Then for the device. |
| sign-in | the code is typed at `real-debrid.com/device`. |
| seek | seek forward and back on a Real-Debrid link. This also answers the owed fact on HTTP Range. |
| HDR10 | an HDR10 file. The TV shows its HDR mark. `$videoFormat` reads `.hdr10`. |
| Dolby Vision | a profile 8 file. The TV shows its Dolby Vision mark. `$videoFormat` reads `.dolbyVision`. |

The TV marks need a person in front of the TV. Build first, then hand over the steps once.

## not in this build

SMB · posters · a library · search · profile 7 tests · TrueHD or DTS:X height channels · the App Store · design.

## when done

A fresh subagent tries to refute the build. Then update DECISIONS, and commit. Stage by path.
