import SwiftUI
import WatchConnectivity

@main
struct BlueYourselfWatchApp: App {
    @StateObject private var authSyncManager = AuthSyncManager.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(authSyncManager)
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var authSyncManager: AuthSyncManager

    var body: some View {
        if authSyncManager.isAuthenticated {
            FeedView()
        } else {
            UnauthenticatedView()
        }
    }
}

struct UnauthenticatedView: View {
    @EnvironmentObject var authSyncManager: AuthSyncManager
    @State private var showingDebugLogin = false

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "iphone.and.arrow.forward")
                .font(.system(size: 40))
                .foregroundColor(Color(red: 0.53, green: 0.81, blue: 0.92))

            Text("Sign In Required")
                .font(.headline)

            Text("Open blue_yourself on your iPhone to sign in with Bluesky.")
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)

            #if DEBUG
            Button("Debug Sign In") {
                showingDebugLogin = true
            }
            .font(.caption2)
            .padding(.top, 8)
            .sheet(isPresented: $showingDebugLogin) {
                DebugLoginView()
            }
            #endif
        }
        .padding()
    }
}

#if DEBUG
struct DebugLoginView: View {
    @EnvironmentObject var authSyncManager: AuthSyncManager
    @Environment(\.dismiss) private var dismiss
    @State private var handle = UserDefaults.standard.string(forKey: "debug_handle") ?? ""
    @State private var appPassword = UserDefaults.standard.string(forKey: "debug_password") ?? ""
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                Text("Debug Login")
                    .font(.system(size: 14, weight: .semibold))

                TextField("Handle", text: $handle)
                    .font(.system(size: 12))
                    .textContentType(.username)

                SecureField("App Password", text: $appPassword)
                    .font(.system(size: 12))

                if let error = errorMessage {
                    Text(error)
                        .font(.system(size: 10))
                        .foregroundColor(.red)
                }

                Button(isLoading ? "..." : "Sign In") {
                    // Save for next time
                    UserDefaults.standard.set(handle, forKey: "debug_handle")
                    UserDefaults.standard.set(appPassword, forKey: "debug_password")
                    Task { await debugSignIn() }
                }
                .disabled(handle.isEmpty || appPassword.isEmpty || isLoading)

                Button("Cancel") {
                    dismiss()
                }
                .font(.system(size: 11))
                .foregroundColor(.secondary)
            }
            .padding(.horizontal, 8)
        }
    }

    private func debugSignIn() async {
        isLoading = true
        errorMessage = nil

        do {
            // Direct API call to get session
            let result = try await createSession(handle: handle, appPassword: appPassword)

            // Store in AuthSyncManager
            authSyncManager.debugSetAuth(
                accessToken: result.accessJwt,
                refreshToken: result.refreshJwt,
                userDID: result.did
            )

            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    private func createSession(handle: String, appPassword: String) async throws -> SessionResponse {
        let url = URL(string: "https://bsky.social/xrpc/com.atproto.server.createSession")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = ["identifier": handle, "password": appPassword]
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw NSError(domain: "Auth", code: 401, userInfo: [NSLocalizedDescriptionKey: "Invalid credentials"])
        }

        return try JSONDecoder().decode(SessionResponse.self, from: data)
    }
}

private struct SessionResponse: Decodable {
    let did: String
    let handle: String
    let accessJwt: String
    let refreshJwt: String
}
#endif

#Preview {
    ContentView()
        .environmentObject(AuthSyncManager.shared)
}
