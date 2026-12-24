# decisions

Append-only. Newest at top. Nevil's rulings only, in his words where on file.

## D-14 · 14 dec 2026 · the project is called watch us glow
"actually, rename the whole project to watch us glow". Replaces catch me in the air (D-09). The app name on the TV, the targets, the scheme, the Xcode project, the source folders and the timer files say it. Code name `watchusglow`. Kept on purpose: the bundle ids `local.ipodtouch` and `local.ipodtouch.tests`, and the Keychain service `local.ipodtouch.realdebrid`, so the sign-in survives.

## D-13 · 14 dec 2026 · ready for the public repo
"just do all of your picks". (1) The public repo starts with a fresh history, never the old one. (2) The licence holder line stays `Copyright (c) 2026 Nevil Hitesh`. (3) The `DEVELOPMENT_TEAM` line is never committed.

## D-12 · 14 dec 2026 · the Mac renews the 7 days
"A" (his pick between A, a silent timer on the Mac, cost 0, and B, the Apple Developer Program, US$99 a year). D-08 holds: no paid account.

## D-11 · 27 nov 2026 · the folder takes the name
"Quit, rename folder" (his pick on a two-button question: rename the folder too, or keep it). The folder is `catch me in the air`. The rename of D-09 was made the same day.

## D-10 · 19 nov 2026 · the licence of our own code
"MIT license". MIT for the code we write. Libraries keep their own licences (see CREDITS.md).

## D-09 · 19 nov 2026 · the name, changed · replaces D-07
"change name to - catch me in the air". The app is called catch me in the air. This ends the Apple "iPod touch" flag. The code, the Xcode target and the folder said ipod touch until the rename of 27 nov 2026 (D-11). The bundle id and the Keychain service still carry the old name.

## D-08 · 18 nov 2026 · free only
"figure out a free solution, no paid stuff from our end". No Apple Developer Program, no paid licence. Signing is by a free Apple ID.

## D-07 · 18 nov 2026 · the name
"name: ipod touch".

## D-06 · 18 nov 2026 · the engine is AetherEngine
"option 1". We build the app and the screens on AetherEngine. We do not write the join ourselves. Narrows D-05: same parts, already written, open source.

## D-05 · 12 nov 2026 · our own join
"option 1". The engine is FFmpeg plus Apple's own video parts, fully open source. No paid KSPlayer licence. Replaces D-03.

## D-04 · 12 nov 2026 · a debrid service is a source
The app needs an account at a debrid service. It is written against the Real-Debrid API.

## D-03 · 12 nov 2026 · build on KSPlayer · replaced by D-05
"okay cool let's build on 1". Replaced the same day. KSPlayer keeps Dolby Vision in its paid version, and its free Apple TV build has no source.

## D-02 · 12 nov 2026 · dolby vision and HDR10
"I need it to work for dolby vision, and HDR10 files too · encoding is the most important".

## D-01 · 11 nov 2026 · the project
A player for Apple TV, in the line of Infuse, built on open source code, and open source itself.
