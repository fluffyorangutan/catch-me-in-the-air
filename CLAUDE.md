# watch us glow · anchor

**What it is.** A native Apple TV app that plays the video files in a debrid service account with real Dolby Vision and HDR10. Open source. Started 12 nov 2026.

**Name.** watch us glow (Nevil, 14 dec 2026, D-14). Was catch me in the air (D-09), before that ipod touch (D-07). The code name is `watchusglow`. The bundle id `local.ipodtouch` and the Keychain service keep the old name on purpose: do not change them without his ruling. **Licence of our code:** MIT (D-10).

**Money.** Free to build (D-08). No paid Apple programme, no paid licence. D-08 covers the build and signing path only. Each user brings a debrid service account and its cost.

**Decisions:** [DECISIONS.md](DECISIONS.md). **Credits:** [CREDITS.md](CREDITS.md). **Release stamp:** [VERSION](VERSION), one line, bundled into the app and shown as the last line of the credits screen.

## the cast

| who | part |
|---|---|
| Nevil | owner · design · final word · installs and deploys by hand |
| Fable | direction · briefs · gates |
| Opus | builds |
| Sonnet | research fan-out |

## the one requirement

**Dolby Vision and HDR10 files must play as they are.** His word, 12 nov 2026: "encoding is the most important". A build that loses Dolby Vision fails, however good the screens are.

## where truth lives

- [reference/research_2026-11-12.md](reference/research_2026-11-12.md) · every checked fact, with its source and a C or U mark.
- [briefs/2026-11-18_first_build.md](briefs/2026-11-18_first_build.md) · the brief for the first build.

## gotchas

- **Xcode path.** If `xcode-select` points at the Command Line Tools, put `export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` before every `xcodebuild` or `xcrun`. Do not use sudo.
- **The Team ID line stays out of git.** Xcode writes `DEVELOPMENT_TEAM` into `app/watchusglow.xcodeproj/project.pbxproj`. This repo goes public. Do not commit that line without his yes.
- **Free Apple ID signing.** The app on the TV stops after 7 days. A reinstall from the Mac renews it: `tools/renew.sh`, or by itself with `tools/timer.sh on` (D-12). After a code change, run `tools/timer.sh on` again, or the timer installs the old code. No TestFlight, no App Store.
- **Disk.** Check `df -h /System/Volumes/Data` before a large build.
- **Outside code.** Read code from the web before a build of it. Ask Nevil before a build of new outside code.
- **Debrid service.** The app needs an account at a debrid service. It is written against the Real-Debrid API. It lists and plays the files in the signed-in account. It does not search for films. No relay server; the terms forbid one.
- **Patents.** Engine options for the Dolby Vision enhancement layer and for TrueHD or DTS:X height channels carry a patent warning. They stay off.

## the gates

1. A Dolby Vision profile 8 file shows the Dolby Vision mark on the TV.
2. An HDR10 file shows the HDR mark on the TV.
3. Seek works on a Real-Debrid link.
4. [CREDITS.md](CREDITS.md) has a row for every library, with licence and link.
5. Hygiene: no em dashes, lowercase headers, short plain sentences. No words on screens.

## how to work here

Read this file. Plan on Fable, build on Opus, one fresh subagent refutes, run the gates, update DECISIONS, commit.
