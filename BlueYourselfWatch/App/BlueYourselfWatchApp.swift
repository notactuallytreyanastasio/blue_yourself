import SwiftUI
import WatchConnectivity

@main
struct BlueYourselfWatchApp: App {
    @StateObject private var authSyncManager = AuthSyncManager.shared
    @StateObject private var themeManager = ThemeManager.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(authSyncManager)
                .environmentObject(themeManager)
                .preferredColorScheme(themeManager.isDarkMode ? .dark : .light)
        }
    }
}

// MARK: - Theme Manager

final class ThemeManager: ObservableObject {
    static let shared = ThemeManager()

    @Published var isDarkMode: Bool {
        didSet {
            UserDefaults.standard.set(isDarkMode, forKey: "isDarkMode")
        }
    }

    private init() {
        // Default to light mode (false), load saved preference
        self.isDarkMode = UserDefaults.standard.object(forKey: "isDarkMode") as? Bool ?? false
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

// MARK: - Settings View

struct SettingsView: View {
    @EnvironmentObject var themeManager: ThemeManager
    @EnvironmentObject var authSyncManager: AuthSyncManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text("Settings")
                    .font(.system(size: 14, weight: .semibold))

                // Theme toggle
                Toggle(isOn: $themeManager.isDarkMode) {
                    HStack {
                        Image(systemName: themeManager.isDarkMode ? "moon.fill" : "sun.max.fill")
                            .font(.system(size: 14))
                        Text("Dark Mode")
                            .font(.system(size: 12))
                    }
                }
                .toggleStyle(.switch)

                Divider()

                // Sign out button
                Button(role: .destructive) {
                    authSyncManager.clearAuth()
                    dismiss()
                } label: {
                    HStack {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                            .font(.system(size: 12))
                        Text("Sign Out")
                            .font(.system(size: 12))
                    }
                }

                Button("Done") {
                    dismiss()
                }
                .font(.system(size: 11))
                .foregroundColor(.secondary)
            }
            .padding()
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(AuthSyncManager.shared)
        .environmentObject(ThemeManager.shared)
}
