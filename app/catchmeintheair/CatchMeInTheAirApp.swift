import SwiftUI
import AetherEngine

@main
struct CatchMeInTheAirApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
        }
    }
}

@MainActor
final class AppModel: ObservableObject {
    /// One engine for the life of the app.
    let engine: AetherEngine?
    let client: RDClient
    @Published var signedIn: Bool?
    /// Debug only: `-testURL <url>` plays one URL directly, with no sign-in. Menu clears it.
    @Published var testURL: URL?

    init() {
        engine = try? AetherEngine()
        // The app plays no audio of its own (guide.md, Who owns the audio session).
        engine?.deactivatesAudioSessionOnStop = true
        client = RDClient(store: KeychainCredentialStore())
        #if DEBUG
        testURL = UserDefaults.standard.string(forKey: "testURL").flatMap { URL(string: $0) }
        #else
        testURL = nil
        #endif
    }

    func checkSignIn() async {
        signedIn = await client.isSignedIn()
    }
}

struct RootView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Group {
            if let engine = model.engine, let url = model.testURL {
                PlayerView(engine: engine, url: url) { model.testURL = nil }
            } else if model.engine == nil {
                Image(systemName: "exclamationmark.triangle")
                    .font(.largeTitle)
            } else {
                switch model.signedIn {
                case .none:
                    ProgressView()
                case .some(false):
                    SignInView(client: model.client) { model.signedIn = true }
                case .some(true):
                    FilesView(model: model)
                }
            }
        }
        .task { await model.checkSignIn() }
    }
}
