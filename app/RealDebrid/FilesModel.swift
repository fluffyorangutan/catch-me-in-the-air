import Foundation
import Combine

/// The files list behind the files screen.
@MainActor
final class FilesModel: ObservableObject {
    @Published var files: [RDDownload] = []
    @Published var loading = false
    @Published var failed = false
    /// True once one load has ended, and it stays true. The rows under the files wait for it:
    /// a row that is alone on screen takes the focus, and tvOS then leaves it drawn mid-list
    /// when the files arrive above it (tvOS focus behaviour).
    @Published private(set) var loadedOnce = false
    private var generation = 0
    private var incoming: [RDDownload] = []
    private var seenIDs: Set<String> = []
    private var showsPagesAsTheyArrive = true

    /// Whether the rows under the files show. Also off while a retry runs over an empty list,
    /// or `credits` can take the focus again.
    var showsFooter: Bool { loadedOnce && !(loading && files.isEmpty) }

    /// The first load shows the list page by page. A reload over rows already shown swaps them
    /// once, at the end, so the list never shrinks under the focus. A failed load keeps the
    /// rows shown and sets `failed`.
    /// Returns false when the account is signed out.
    func reload(client: RDClient) async -> Bool {
        generation += 1
        let mine = generation
        incoming = []
        seenIDs = []
        showsPagesAsTheyArrive = files.isEmpty
        loading = true
        defer {
            if mine == generation {
                loading = false
                loadedOnce = true
            }
        }
        do {
            try await client.allDownloads { [weak self] page in
                await self?.receive(page, generation: mine)
            }
            if mine == generation {
                files = incoming
                failed = false
            }
            return true
        } catch RDError.notSignedIn {
            return false
        } catch RDError.signedOut {
            return false
        } catch {
            if mine == generation {
                // The rows shown come from a load that failed too: keep whichever got further.
                if failed && incoming.count > files.count { files = incoming }
                failed = true
            }
            return true
        }
    }

    func receive(_ page: [RDDownload], generation mine: Int) {
        guard mine == generation else { return }
        // One row for each id. `ForEach` needs ids that differ, and a page can send a row again.
        // Rows with different ids all stay, also when name and size are the same.
        incoming.append(contentsOf: page.filter { seenIDs.insert($0.id).inserted })
        if showsPagesAsTheyArrive { files = incoming }
    }
}
