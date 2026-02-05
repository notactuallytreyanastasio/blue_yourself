import Foundation
import WatchConnectivity

/// Manages authentication state synchronization between iOS and watchOS.
/// On iOS: Sends auth tokens to watch after successful OAuth.
/// On watchOS: Receives tokens and stores them for API access.
final class AuthSyncManager: NSObject, ObservableObject {
    static let shared = AuthSyncManager()

    @Published private(set) var isAuthenticated = false
    @Published private(set) var accessToken: String?
    @Published private(set) var refreshToken: String?
    @Published private(set) var userDID: String?

    private var session: WCSession?

    private override init() {
        super.init()
        setupWatchConnectivity()
    }

    // MARK: - Setup

    private func setupWatchConnectivity() {
        guard WCSession.isSupported() else { return }
        session = WCSession.default
        session?.delegate = self
        session?.activate()
    }

    // MARK: - iOS: Send Auth to Watch

    #if os(iOS)
    /// Sends authentication tokens to the paired Apple Watch.
    func syncAuthToWatch(accessToken: String, refreshToken: String, userDID: String) {
        guard let session = session, session.isPaired, session.isWatchAppInstalled else {
            print("Watch not available for auth sync")
            return
        }

        let message: [String: Any] = [
            "type": "auth",
            "accessToken": accessToken,
            "refreshToken": refreshToken,
            "userDID": userDID
        ]

        // Use transferUserInfo for guaranteed delivery
        session.transferUserInfo(message)

        // Also try immediate message for faster sync
        if session.isReachable {
            session.sendMessage(message, replyHandler: nil) { error in
                print("Failed to send auth message: \(error)")
            }
        }
    }

    /// Clears authentication on the watch.
    func clearAuth() {
        guard let session = session, session.isPaired else { return }

        let message: [String: Any] = ["type": "signout"]
        session.transferUserInfo(message)

        if session.isReachable {
            session.sendMessage(message, replyHandler: nil, errorHandler: nil)
        }

        DispatchQueue.main.async {
            self.isAuthenticated = false
            self.accessToken = nil
            self.refreshToken = nil
            self.userDID = nil
        }
    }

    /// Syncs a refreshed access token to the watch.
    func syncRefreshedToken(accessToken: String) {
        guard let session = session, session.isPaired, session.isWatchAppInstalled else {
            return
        }

        let message: [String: Any] = [
            "type": "tokenRefresh",
            "accessToken": accessToken
        ]

        session.transferUserInfo(message)

        if session.isReachable {
            session.sendMessage(message, replyHandler: nil, errorHandler: nil)
        }

        DispatchQueue.main.async {
            self.accessToken = accessToken
        }
    }
    #endif

    // MARK: - watchOS: Receive Auth from iOS

    #if os(watchOS)
    func clearAuth() {
        DispatchQueue.main.async {
            self.isAuthenticated = false
            self.accessToken = nil
            self.refreshToken = nil
            self.userDID = nil
        }
        // Clear from local storage
        UserDefaults.standard.removeObject(forKey: "accessToken")
        UserDefaults.standard.removeObject(forKey: "refreshToken")
        UserDefaults.standard.removeObject(forKey: "userDID")
    }

    private func handleAuthMessage(_ message: [String: Any]) {
        guard let type = message["type"] as? String else { return }

        switch type {
        case "signout":
            clearAuth()

        case "auth":
            guard let accessToken = message["accessToken"] as? String,
                  let refreshToken = message["refreshToken"] as? String,
                  let userDID = message["userDID"] as? String else {
                return
            }

            // Store tokens
            UserDefaults.standard.set(accessToken, forKey: "accessToken")
            UserDefaults.standard.set(refreshToken, forKey: "refreshToken")
            UserDefaults.standard.set(userDID, forKey: "userDID")

            DispatchQueue.main.async {
                self.accessToken = accessToken
                self.refreshToken = refreshToken
                self.userDID = userDID
                self.isAuthenticated = true
            }

        case "tokenRefresh":
            guard let accessToken = message["accessToken"] as? String else { return }

            // Update access token only
            UserDefaults.standard.set(accessToken, forKey: "accessToken")

            DispatchQueue.main.async {
                self.accessToken = accessToken
            }

        default:
            break
        }
    }

    func loadStoredAuth() {
        guard let accessToken = UserDefaults.standard.string(forKey: "accessToken"),
              let refreshToken = UserDefaults.standard.string(forKey: "refreshToken"),
              let userDID = UserDefaults.standard.string(forKey: "userDID") else {
            return
        }

        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.userDID = userDID
        self.isAuthenticated = true
    }

    #if DEBUG
    /// Debug method to manually set auth for simulator testing
    func debugSetAuth(accessToken: String, refreshToken: String, userDID: String) {
        // Store tokens
        UserDefaults.standard.set(accessToken, forKey: "accessToken")
        UserDefaults.standard.set(refreshToken, forKey: "refreshToken")
        UserDefaults.standard.set(userDID, forKey: "userDID")

        DispatchQueue.main.async {
            self.accessToken = accessToken
            self.refreshToken = refreshToken
            self.userDID = userDID
            self.isAuthenticated = true
        }
    }
    #endif
    #endif
}

// MARK: - WCSessionDelegate

extension AuthSyncManager: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if let error = error {
            print("WCSession activation failed: \(error)")
        }
        #if os(watchOS)
        loadStoredAuth()
        #endif
    }

    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
    #endif

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        #if os(watchOS)
        handleAuthMessage(message)
        #endif
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        #if os(watchOS)
        handleAuthMessage(userInfo)
        #endif
    }
}
