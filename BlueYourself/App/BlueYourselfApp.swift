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
    @State private var isSigningIn = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 30) {
            Spacer()

            Image(systemName: "cloud.fill")
                .font(.system(size: 80))
                .foregroundColor(Color(red: 0.53, green: 0.81, blue: 0.92)) // Sky blue

            Text("blue_yourself")
                .font(.largeTitle)
                .fontWeight(.bold)

            Text("Bluesky for Apple Watch")
                .font(.subheadline)
                .foregroundColor(.secondary)

            Spacer()

            if let error = errorMessage {
                Text(error)
                    .foregroundColor(.red)
                    .font(.caption)
            }

            Button(action: signIn) {
                HStack {
                    if isSigningIn {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    } else {
                        Image(systemName: "person.fill")
                    }
                    Text(isSigningIn ? "Signing in..." : "Sign in with Bluesky")
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color(red: 0.53, green: 0.81, blue: 0.92))
                .foregroundColor(.white)
                .cornerRadius(12)
            }
            .disabled(isSigningIn)
            .padding(.horizontal)

            Spacer()
        }
        .padding()
    }

    private func signIn() {
        isSigningIn = true
        errorMessage = nil

        Task {
            do {
                try await authManager.signIn()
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
