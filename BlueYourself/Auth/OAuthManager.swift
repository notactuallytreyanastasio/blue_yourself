import Foundation
import AuthenticationServices

/// Manages Bluesky OAuth authentication for the iOS companion app.
/// Handles the OAuth flow and syncs tokens to the Apple Watch via WatchConnectivity.
@MainActor
final class OAuthManager: ObservableObject {
    @Published private(set) var isAuthenticated = false
    @Published private(set) var userHandle: String?
    @Published private(set) var userDID: String?

    private let authSyncManager = AuthSyncManager.shared

    init() {
        loadStoredSession()
    }

    // MARK: - Public API

    /// Initiates the Bluesky OAuth sign-in flow.
    /// - Throws: AuthError if authentication fails
    func signIn() async throws {
        // TODO: Implement OAuth flow with ATProtoKit
        // 1. Create OAuth session with ASWebAuthenticationSession
        // 2. Exchange code for tokens
        // 3. Store tokens in Keychain
        // 4. Sync to watch via AuthSyncManager
        throw AuthError.notImplemented
    }

    /// Signs out the current user and clears all tokens.
    func signOut() {
        clearStoredSession()
        authSyncManager.clearAuth()
        isAuthenticated = false
        userHandle = nil
        userDID = nil
    }

    /// Refreshes the access token if needed.
    func refreshTokenIfNeeded() async throws {
        // TODO: Implement token refresh
        throw AuthError.notImplemented
    }

    // MARK: - Private

    private func loadStoredSession() {
        // Load tokens from Keychain
        guard let accessToken = KeychainHelper.loadString(forKey: .accessToken),
              let _ = KeychainHelper.loadString(forKey: .refreshToken),
              let did = KeychainHelper.loadString(forKey: .userDID) else {
            // No valid stored session
            return
        }

        // Valid tokens exist - restore session
        self.userDID = did
        self.userHandle = KeychainHelper.loadString(forKey: .userHandle)
        self.isAuthenticated = true

        // Sync to watch in case it doesn't have the tokens
        if let refreshToken = KeychainHelper.loadString(forKey: .refreshToken) {
            authSyncManager.syncAuthToWatch(
                accessToken: accessToken,
                refreshToken: refreshToken,
                userDID: did
            )
        }
    }

    private func clearStoredSession() {
        // Clear all tokens from Keychain
        KeychainHelper.clearAll()
    }
}

// MARK: - Auth Errors

enum AuthError: LocalizedError {
    case notImplemented
    case invalidResponse
    case tokenExchangeFailed
    case userCancelled

    var errorDescription: String? {
        switch self {
        case .notImplemented:
            return "Authentication not yet implemented"
        case .invalidResponse:
            return "Invalid response from Bluesky"
        case .tokenExchangeFailed:
            return "Failed to exchange authorization code for tokens"
        case .userCancelled:
            return "Sign in was cancelled"
        }
    }
}
