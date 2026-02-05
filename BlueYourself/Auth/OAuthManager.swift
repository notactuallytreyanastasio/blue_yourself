import Foundation
import AuthenticationServices
import ATProtoKit

/// Manages Bluesky OAuth authentication for the iOS companion app.
/// Handles the OAuth flow and syncs tokens to the Apple Watch via WatchConnectivity.
@MainActor
final class OAuthManager: ObservableObject {
    @Published private(set) var isAuthenticated = false
    @Published private(set) var userHandle: String?
    @Published private(set) var userDID: String?

    private let authSyncManager = AuthSyncManager.shared
    private var atProtoConfig: ATProtocolConfiguration?

    init() {
        loadStoredSession()
    }

    // MARK: - Public API

    /// Initiates the Bluesky OAuth sign-in flow.
    /// Note: For MVP, this is a placeholder. Use signIn(handle:appPassword:) instead.
    /// - Throws: AuthError if authentication fails
    func signIn() async throws {
        // For MVP, we use app password authentication
        // Full OAuth flow will be implemented later
        throw AuthError.notImplemented
    }

    /// Signs in with handle and app password.
    /// - Parameters:
    ///   - handle: User's Bluesky handle (e.g., "user.bsky.social")
    ///   - appPassword: App-specific password from Bluesky settings
    func signIn(handle: String, appPassword: String) async throws {
        let config = ATProtocolConfiguration()
        self.atProtoConfig = config

        do {
            // Authenticate with app password using ATProtoKit
            try await config.authenticate(with: handle, password: appPassword)

            // Get session info from keychain (ATProtoKit stores it there)
            let accessToken = try await config.keychainProtocol.retrieveAccessToken()
            let refreshToken = try await config.keychainProtocol.retrieveRefreshToken()

            // Get user session from UserSessionRegistry (ATProtoKit registers it after auth)
            if let userSession = await UserSessionRegistry.shared.getSession(for: config.instanceUUID) {
                let did = userSession.sessionDID
                let sessionHandle = userSession.handle

                // Store in our Keychain (for our own persistence)
                KeychainHelper.save(accessToken, forKey: .accessToken)
                KeychainHelper.save(refreshToken, forKey: .refreshToken)
                KeychainHelper.save(did, forKey: .userDID)
                KeychainHelper.save(sessionHandle, forKey: .userHandle)

                // Update state
                self.userDID = did
                self.userHandle = sessionHandle
                self.isAuthenticated = true

                // Sync to watch
                authSyncManager.syncAuthToWatch(
                    accessToken: accessToken,
                    refreshToken: refreshToken,
                    userDID: did
                )
            }

        } catch {
            throw AuthError.tokenExchangeFailed
        }
    }

    /// Signs out the current user and clears all tokens.
    func signOut() {
        clearStoredSession()
        authSyncManager.clearAuth()
        isAuthenticated = false
        userHandle = nil
        userDID = nil
        atProtoConfig = nil
    }

    /// Refreshes the access token if needed.
    func refreshTokenIfNeeded() async throws {
        guard let config = atProtoConfig else {
            throw AuthError.noRefreshToken
        }

        do {
            try await config.ensureValidToken()

            // Get updated tokens
            let accessToken = try await config.keychainProtocol.retrieveAccessToken()

            // Update our stored token
            KeychainHelper.save(accessToken, forKey: .accessToken)

            // Sync new access token to watch
            authSyncManager.syncRefreshedToken(accessToken: accessToken)

        } catch {
            throw AuthError.refreshFailed
        }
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

        // Create ATProtoKit config for future API calls
        self.atProtoConfig = ATProtocolConfiguration()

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
    case noRefreshToken
    case refreshFailed
    case networkError

    var errorDescription: String? {
        switch self {
        case .notImplemented:
            return "Authentication not yet implemented"
        case .invalidResponse:
            return "Invalid response from Bluesky"
        case .tokenExchangeFailed:
            return "Failed to authenticate with Bluesky"
        case .userCancelled:
            return "Sign in was cancelled"
        case .noRefreshToken:
            return "No refresh token available"
        case .refreshFailed:
            return "Failed to refresh access token"
        case .networkError:
            return "Network error occurred"
        }
    }
}
