# credits

## who

| who | part |
|---|---|
| Nevil Hitesh | owner · design |

## what AI wrote

| what | by |
|---|---|
| the record files in this repo (README.md · CLAUDE.md · DECISIONS.md · briefs/ · this file · reference/) | Claude |
| the cleaning for the public repo (7 dec 2026) | Claude |
| the research in reference/ | Claude, from the linked sources |
| the app code in app/ (first build, 18 nov 2026 · fixes, 27 nov 2026) | Claude |
| the scripts in tools/ (14 dec 2026) | Claude |

## our own code

| part | licence |
|---|---|
| watch us glow (was catch me in the air, ipod touch) · the code | MIT · Copyright (c) 2026 Nevil Hitesh (D-10) · [LICENSE](LICENSE), also bundled as [LICENSES/MIT.txt](LICENSES/MIT.txt) |
| watch us glow · the words (README.md · the record files · briefs/ · reference/) | CC BY 4.0 · Copyright (c) 2026 Nevil Hitesh · [LICENSES/CC-BY-4.0.txt](LICENSES/CC-BY-4.0.txt) |

## code and libraries taken in

Versions as Swift Package Manager resolved them on 18 nov 2026, read off `app/watchusglow.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved` and the build records in the checkouts. All optional engine traits are off. Licence texts are in [LICENSES/](LICENSES/), copied from those checkouts.

| library | version | maker | licence | link | text |
|---|---|---|---|---|---|
| AetherEngine | 7.70.0 · 3cfe848106482150209281c176ed72df5ac2674c | Vincent Herbst | LGPL-3.0 with an App Store / DRM exception | https://github.com/superuser404notfound/AetherEngine/tree/7.70.0 | [LICENSES/AetherEngine.LGPL-3.0-with-exception.txt](LICENSES/AetherEngine.LGPL-3.0-with-exception.txt) |
| FFmpegBuild | 3.15.0 · d445e6daa180db73f12d47606a00c914f682e278 | Vincent Herbst | LGPL-2.1 | https://github.com/superuser404notfound/FFmpegBuild/tree/3.15.0 | [LICENSES/FFmpeg.LGPL-2.1.txt](LICENSES/FFmpeg.LGPL-2.1.txt) |
| FFmpeg (in FFmpegBuild, dynamic frameworks) | n8.1.3 · 1041abdc962f4cc4f394aa8de9dc5236c0c3b9e7 | the FFmpeg developers | LGPL-2.1-or-later | https://ffmpeg.org · source as built: https://github.com/superuser404notfound/FFmpegBuild/tree/3.15.0 | [LICENSES/FFmpeg.LGPL-2.1.txt](LICENSES/FFmpeg.LGPL-2.1.txt) |
| dav1d (in FFmpegBuild) | 1.5.4 · 54706fc6bc0cdecab7e9593974a4039cc038fca7 | VideoLAN and dav1d authors | BSD-2-Clause | https://code.videolan.org/videolan/dav1d | [LICENSES/dav1d.BSD-2-Clause.txt](LICENSES/dav1d.BSD-2-Clause.txt) |
| zimg (in FFmpegBuild) | release-3.0.6 · f819b14e8f39d1282400b0d9543e8ef73c1b2bbd | sekrit-twc | WTFPL | https://github.com/sekrit-twc/zimg | [LICENSES/zimg.WTFPL.txt](LICENSES/zimg.WTFPL.txt) |
| libzvbi (in FFmpegBuild) | v0.2.46 · 34bb6f660c5c1bacd4a66cc7b22311e4ca3c1ab5 | zapping-vbi | LGPL-2.0-or-later (conveyed under LGPL-2.1) · `ure.c` MIT | https://github.com/zapping-vbi/zvbi | [LICENSES/FFmpeg.LGPL-2.1.txt](LICENSES/FFmpeg.LGPL-2.1.txt) · [LICENSES/libzvbi-ure.MIT.txt](LICENSES/libzvbi-ure.MIT.txt) |
| LibDovi | 2.2.0 · caff700968700467c089a3f38c8b4180620518b5 | Vincent Herbst (packaging) | MIT | https://github.com/superuser404notfound/LibDovi/tree/2.2.0 | [LICENSES/LibDovi-and-libdovi.MIT.txt](LICENSES/LibDovi-and-libdovi.MIT.txt) |
| libdovi · dolby_vision crate (in LibDovi) | 3.4.0 (dovi_tool tag libdovi-3.4.0) | quietvoid and contributors | MIT (dual MIT OR Apache-2.0, used as MIT) | https://github.com/quietvoid/dovi_tool | [LICENSES/LibDovi-and-libdovi.MIT.txt](LICENSES/LibDovi-and-libdovi.MIT.txt) |
| Anime4K (compiled into the engine) | commit 7684e9586f8dcc738af08a1cdceb024cc184f426 | bloc97 | MIT | https://github.com/bloc97/Anime4K | [LICENSES/Anime4K.MIT.txt](LICENSES/Anime4K.MIT.txt) |
| SMBClient (resolved, not linked: the app links `AetherEngine` only, not `AetherEngineSMB`) | 0.3.1 · e636c2b2458930770932a36d311ec9d478575b90 | Kishikawa Katsumi | MIT | https://github.com/kishikawakatsumi/SMBClient | [LICENSES/SMBClient.MIT.txt](LICENSES/SMBClient.MIT.txt) |
| LibTrueHD | not resolved (trait `TrueHDObjectAudio` off) | | | | |

**FFmpeg source and configure line.** The source as built is FFmpegBuild at tag 3.15.0: its `BUILD-INFO.txt` holds the configure line per slice, its `build.sh` holds the patches. The app's credits screen shows the same two FFmpeg links as this file.

**GPL-3.0 text.** LGPL-3.0 builds on the GPL-3.0. owed · the GPL-3.0 text. No resolved checkout ships it, so it was not copied.

**In the app.** The `LICENSES/` folder is bundled into the app. Each credits row opens its licence text. The rows show the copyright notices that the engine's licensing page asks for (quietvoid for libdovi, bloc97 for Anime4K) and the notice lines of the other licence files.

## fonts

| font | maker | licence |
|---|---|---|
| SF Pro (the tvOS system font) | Apple | system font, not shipped in the app |

## assets

| asset | maker | licence |
|---|---|---|
| none shipped | | |
| owed · the app icon | | |

## used in testing, not shipped

| what | maker | licence | link |
|---|---|---|---|
| Jellyfin test videos (HDR10 · DV P8.1 · DV P5) | Gnattu, as the index page credits | CC BY-SA 4.0, as the index page states | https://repo.jellyfin.org/test-videos/ |

## services

| service | use |
|---|---|
| Real-Debrid API · https://api.real-debrid.com | sign-in and the list of the signed-in user's own files · public open source client id `X245A4XAIBGVM` |
