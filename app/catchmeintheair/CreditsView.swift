import SwiftUI

struct CreditRow: Identifiable, Hashable {
    let name: String
    let version: String
    let maker: String
    let licence: String
    let link: String
    /// Copyright notice lines, as they stand in the licence files.
    var notices: [String] = []
    /// Extra links (for example the source of a binary).
    var source: String = ""
    /// Files in the bundled LICENSES folder.
    var licenceFiles: [String] = []
    var id: String { name }
}

/// Names, licences, links. Versions as resolved by Swift Package Manager for this build.
enum Credits {
    static let rows: [CreditRow] = [
        CreditRow(name: "catch me in the air", version: "", maker: "Nevil Hitesh", licence: "MIT", link: "",
                  notices: ["Copyright (c) 2026 Nevil Hitesh"],
                  licenceFiles: ["MIT.txt"]),
        CreditRow(name: "AetherEngine", version: "7.70.0", maker: "Vincent Herbst", licence: "LGPL-3.0 · App Store / DRM exception",
                  link: "https://github.com/superuser404notfound/AetherEngine/tree/7.70.0",
                  notices: ["Copyright (C) 2026 Vincent Herbst"],
                  licenceFiles: ["AetherEngine.LGPL-3.0-with-exception.txt"]),
        CreditRow(name: "FFmpegBuild", version: "3.15.0", maker: "Vincent Herbst", licence: "LGPL-2.1",
                  link: "https://github.com/superuser404notfound/FFmpegBuild/tree/3.15.0",
                  licenceFiles: ["FFmpeg.LGPL-2.1.txt"]),
        CreditRow(name: "FFmpeg", version: "n8.1.3", maker: "FFmpeg developers", licence: "LGPL-2.1-or-later",
                  link: "https://ffmpeg.org",
                  source: "https://github.com/superuser404notfound/FFmpegBuild/tree/3.15.0",
                  licenceFiles: ["FFmpeg.LGPL-2.1.txt"]),
        CreditRow(name: "dav1d", version: "1.5.4", maker: "VideoLAN and dav1d authors", licence: "BSD-2-Clause",
                  link: "https://code.videolan.org/videolan/dav1d",
                  notices: ["Copyright © 2018-2019, VideoLAN and dav1d authors"],
                  licenceFiles: ["dav1d.BSD-2-Clause.txt"]),
        CreditRow(name: "zimg", version: "3.0.6", maker: "sekrit-twc", licence: "WTFPL",
                  link: "https://github.com/sekrit-twc/zimg",
                  licenceFiles: ["zimg.WTFPL.txt"]),
        CreditRow(name: "libzvbi", version: "0.2.46", maker: "zapping-vbi", licence: "LGPL-2.0-or-later · ure.c MIT",
                  link: "https://github.com/zapping-vbi/zvbi",
                  notices: ["Copyright 1997, 1998, 1999 Computing Research Labs, New Mexico State University"],
                  licenceFiles: ["FFmpeg.LGPL-2.1.txt", "libzvbi-ure.MIT.txt"]),
        CreditRow(name: "LibDovi", version: "2.2.0", maker: "Vincent Herbst", licence: "MIT",
                  link: "https://github.com/superuser404notfound/LibDovi/tree/2.2.0",
                  notices: ["Copyright (c) 2026 Vincent Herbst (packaging, build scripts)"],
                  licenceFiles: ["LibDovi-and-libdovi.MIT.txt"]),
        CreditRow(name: "libdovi · dolby_vision", version: "3.4.0", maker: "quietvoid and contributors", licence: "MIT",
                  link: "https://github.com/quietvoid/dovi_tool",
                  notices: ["Copyright (c) quietvoid and contributors"],
                  licenceFiles: ["LibDovi-and-libdovi.MIT.txt"]),
        CreditRow(name: "Anime4K", version: "7684e95", maker: "bloc97", licence: "MIT",
                  link: "https://github.com/bloc97/Anime4K",
                  notices: ["Copyright (c) 2019-2021 bloc97"],
                  licenceFiles: ["Anime4K.MIT.txt"]),
        CreditRow(name: "Real-Debrid API", version: "1.0", maker: "Real-Debrid", licence: "service", link: "https://api.real-debrid.com"),
        CreditRow(name: "SF Pro", version: "system", maker: "Apple", licence: "system font", link: ""),
        CreditRow(name: "code", version: "", maker: "Claude", licence: "AI", link: ""),
    ]
}

/// The release stamp, read from the bundled VERSION file at the repo root (the one source).
enum Release {
    static let stamp: String = {
        guard let url = Bundle.main.url(forResource: "VERSION", withExtension: nil),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }()
}

struct CreditsView: View {
    var body: some View {
        List {
            ForEach(Credits.rows) { row in
                if row.licenceFiles.isEmpty {
                    Button {} label: { CreditLabel(row: row) }
                } else {
                    NavigationLink { LicenceListView(files: row.licenceFiles) } label: { CreditLabel(row: row) }
                }
            }
            if !Release.stamp.isEmpty {
                Text(Release.stamp)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .focusable()
            }
        }
    }
}

struct CreditLabel: View {
    let row: CreditRow

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 16) {
                Text(row.name)
                if !row.version.isEmpty {
                    Text(row.version).foregroundStyle(.secondary)
                }
            }
            Text("\(row.maker) · \(row.licence)")
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(row.notices, id: \.self) { notice in
                Text(notice)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            ForEach([row.link, row.source].filter { !$0.isEmpty }, id: \.self) { link in
                Text(link)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// One licence file opens straight away; two open a list of their names.
struct LicenceListView: View {
    let files: [String]

    var body: some View {
        if files.count == 1, let file = files.first {
            LicenceTextView(file: file)
        } else {
            List(files, id: \.self) { file in
                NavigationLink(file) { LicenceTextView(file: file) }
            }
        }
    }
}

/// The licence text as the library ships it, from the bundled LICENSES folder.
struct LicenceTextView: View {
    let file: String

    private var paragraphs: [String] {
        guard let url = Bundle.main.url(forResource: file, withExtension: nil, subdirectory: "LICENSES"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .newlines) }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        let parts = paragraphs
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                if parts.isEmpty {
                    Image(systemName: "exclamationmark.triangle")
                }
                ForEach(Array(parts.enumerated()), id: \.offset) { _, paragraph in
                    Text(paragraph)
                        .font(.caption.monospaced())
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .focusable()
                }
            }
            .padding(60)
        }
    }
}
