import SwiftUI
import WatchConnectivity

@main
struct BlueYourselfApp: App {
    @StateObject private var authManager = OAuthManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(authManager)
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var authManager: OAuthManager

    var body: some View {
        NavigationStack {
            if authManager.isAuthenticated {
                AuthenticatedView()
            } else {
                SignInView()
            }
        }
    }
}

struct AuthenticatedView: View {
    @EnvironmentObject var authManager: OAuthManager

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 60))
                .foregroundColor(.green)

            Text("Signed in!")
                .font(.title)

            if let handle = authManager.userHandle {
                Text("@\(handle)")
                    .font(.headline)
                    .foregroundColor(.secondary)
            }

            Text("Open blue_yourself on your Apple Watch to browse your feed.")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding()

            Button("Sign Out") {
                authManager.signOut()
            }
            .foregroundColor(.red)
        }
        .padding()
    }
}

struct SignInView: View {
    @EnvironmentObject var authManager: OAuthManager
    @State private var handle = ""
    @State private var appPassword = ""
    @State private var isSigningIn = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer(minLength: 40)

                Image(systemName: "cloud.fill")
                    .font(.system(size: 60))
                    .foregroundColor(Color(red: 0.53, green: 0.81, blue: 0.92)) // Sky blue

                Text("blue_yourself")
                    .font(.largeTitle)
                    .fontWeight(.bold)

                Text("Bluesky for Apple Watch")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Handle")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        TextField("user.bsky.social", text: $handle)
                            .textContentType(.username)
                            .autocapitalization(.none)
                            .autocorrectionDisabled()
                            .padding()
                            .background(Color(.secondarySystemBackground))
                            .cornerRadius(10)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("App Password")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        SecureField("xxxx-xxxx-xxxx-xxxx", text: $appPassword)
                            .textContentType(.password)
                            .padding()
                            .background(Color(.secondarySystemBackground))
                            .cornerRadius(10)
                    }

                    Text("Create an app password at bsky.app/settings/app-passwords")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal)

                if let error = errorMessage {
                    Text(error)
                        .foregroundColor(.red)
                        .font(.caption)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }

                Button(action: signIn) {
                    HStack {
                        if isSigningIn {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        } else {
                            Image(systemName: "person.fill")
                        }
                        Text(isSigningIn ? "Signing in..." : "Sign In")
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(canSignIn ? Color(red: 0.53, green: 0.81, blue: 0.92) : Color.gray)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }
                .disabled(!canSignIn || isSigningIn)
                .padding(.horizontal)

                Spacer(minLength: 40)
            }
        }
    }

    private var canSignIn: Bool {
        !handle.isEmpty && !appPassword.isEmpty
    }

    private func signIn() {
        isSigningIn = true
        errorMessage = nil

        Task {
            do {
                try await authManager.signIn(handle: handle, appPassword: appPassword)
            } catch {
                errorMessage = error.localizedDescription
            }
            isSigningIn = false
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(OAuthManager())
}
