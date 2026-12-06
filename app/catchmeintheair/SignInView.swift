import SwiftUI

/// Shows the Real-Debrid user code and the address. Nothing else.
struct SignInView: View {
    let client: RDClient
    let onSignedIn: () -> Void

    @State private var userCode: String?
    @State private var failed = false

    var body: some View {
        VStack(spacing: 40) {
            if let userCode {
                Text(userCode)
                    .font(.system(size: 120, weight: .semibold, design: .monospaced))
                Text("real-debrid.com/device")
                    .font(.title2)
            } else if failed {
                Image(systemName: "exclamationmark.triangle")
                    .font(.largeTitle)
            } else {
                ProgressView()
            }
        }
        .task { await run() }
    }

    /// Fetch a code, poll at its interval until it expires, then fetch a new one.
    /// The API answers the credentials poll with an error until the user approves; its docs do not
    /// name that error, so any 4xx counts as "not yet" until `expires_in` runs out.
    /// A cancelled task (the screen closed) makes no further request.
    private func run() async {
        while !Task.isCancelled {
            let code: RDDeviceCode
            do {
                code = try await client.deviceCode()
            } catch {
                if Task.isCancelled { return }
                failed = true
                userCode = nil
                do { try await Task.sleep(for: .seconds(10)) } catch { return }
                continue
            }
            failed = false
            userCode = code.userCode
            let expiry = Date().addingTimeInterval(Double(code.expiresIn))
            let interval = Double(max(code.interval, 1))
            while Date().addingTimeInterval(interval) < expiry {
                do { try await Task.sleep(for: .seconds(interval)) } catch { return }
                if Task.isCancelled { return }
                let done: Bool
                do {
                    done = try await client.pollSignIn(deviceCode: code.deviceCode)
                } catch {
                    // Not a pending answer (5xx, network, refused token exchange): end this poll, fetch a new code.
                    break
                }
                if Task.isCancelled { return }
                if done {
                    onSignedIn()
                    return
                }
            }
        }
    }
}
