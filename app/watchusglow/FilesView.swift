import SwiftUI
import AetherEngine

struct FilesView: View {
    @ObservedObject var model: AppModel
    @StateObject private var list = FilesModel()
    @State private var playing: RDDownload?

    var body: some View {
        NavigationStack {
            List {
                if list.failed {
                    Section {
                        Button { Task { await reload() } } label: {
                            Image(systemName: "exclamationmark.triangle")
                        }
                    }
                }
                Section {
                    ForEach(list.files) { file in
                        Button { playing = file } label: { FileRow(file: file) }
                    }
                }
                // Not while the list is empty and loading (see `FilesModel.loadedOnce`).
                if list.showsFooter {
                    Section {
                        NavigationLink("credits") { CreditsView() }
                        Button("sign out") {
                            Task {
                                try? await model.client.signOut()
                                model.signedIn = false
                            }
                        }
                    }
                }
            }
            .overlay {
                if list.loading && list.files.isEmpty {
                    ProgressView()
                }
            }
        }
        .task { await reload() }
        .fullScreenCover(item: $playing) { file in
            if let engine = model.engine, let url = URL(string: file.download) {
                PlayerView(engine: engine, url: url) { playing = nil }
            }
        }
    }

    private func reload() async {
        if await !list.reload(client: model.client) {
            model.signedIn = false
        }
    }
}

struct FileRow: View {
    let file: RDDownload

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(file.filename)
                .lineLimit(2)
            HStack(spacing: 16) {
                Text(ByteCountFormatter.string(fromByteCount: file.filesize, countStyle: .file))
                if let date = file.generated {
                    Text(date, format: .dateTime.year().month(.twoDigits).day(.twoDigits))
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}
