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
        }
        .padding()
    }
}

#Preview {
    ContentView()
        .environmentObject(AuthSyncManager.shared)
}
