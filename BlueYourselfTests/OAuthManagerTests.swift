import XCTest
@testable import BlueYourself

/// Tests for the OAuth authentication manager.
/// Following TDD: these tests define expected behavior before implementation.
final class OAuthManagerTests: XCTestCase {

    var sut: OAuthManager!

    @MainActor
    override func setUp() {
        super.setUp()
        // Clear any stored auth before each test
        KeychainHelper.clearAll()
        sut = OAuthManager()
    }

    @MainActor
    override func tearDown() {
        KeychainHelper.clearAll()
        sut = nil
        super.tearDown()
    }

    // MARK: - Initial State Tests

    @MainActor
    func testInitialState_isNotAuthenticated() {
        XCTAssertFalse(sut.isAuthenticated, "Should not be authenticated initially")
    }

    @MainActor
    func testInitialState_hasNoUserHandle() {
        XCTAssertNil(sut.userHandle, "Should have no user handle initially")
    }

    @MainActor
    func testInitialState_hasNoUserDID() {
        XCTAssertNil(sut.userDID, "Should have no user DID initially")
    }

    // MARK: - Sign Out Tests

    @MainActor
    func testSignOut_clearsAuthenticationState() {
        // Given: We're authenticated (mock state)
        // When: We sign out
        sut.signOut()

        // Then: Should be unauthenticated
        XCTAssertFalse(sut.isAuthenticated)
        XCTAssertNil(sut.userHandle)
        XCTAssertNil(sut.userDID)
    }

    @MainActor
    func testSignOut_clearsKeychainTokens() {
        // Given: Tokens exist in Keychain
        KeychainHelper.save("test_access_token", forKey: .accessToken)
        KeychainHelper.save("test_refresh_token", forKey: .refreshToken)
        KeychainHelper.save("did:plc:test", forKey: .userDID)

        // When: Sign out
        sut.signOut()

        // Then: Tokens should be cleared
        XCTAssertNil(KeychainHelper.loadString(forKey: .accessToken))
        XCTAssertNil(KeychainHelper.loadString(forKey: .refreshToken))
        XCTAssertNil(KeychainHelper.loadString(forKey: .userDID))
    }

    // MARK: - Stored Session Tests

    @MainActor
    func testLoadStoredSession_withValidTokens_setsAuthenticated() {
        // Given: Valid tokens in Keychain
        KeychainHelper.save("stored_access_token", forKey: .accessToken)
        KeychainHelper.save("stored_refresh_token", forKey: .refreshToken)
        KeychainHelper.save("did:plc:stored", forKey: .userDID)
        KeychainHelper.save("stored.bsky.social", forKey: .userHandle)

        // When: Create new OAuthManager (loads stored session)
        let manager = OAuthManager()

        // Then: Should be authenticated with stored values
        // Note: This test will fail until loadStoredSession is implemented
        XCTAssertTrue(manager.isAuthenticated, "Should be authenticated with stored tokens")
        XCTAssertEqual(manager.userDID, "did:plc:stored")
        XCTAssertEqual(manager.userHandle, "stored.bsky.social")
    }

    @MainActor
    func testLoadStoredSession_withNoTokens_remainsUnauthenticated() {
        // Given: No tokens in Keychain (cleared in setUp)

        // When: Create new OAuthManager
        let manager = OAuthManager()

        // Then: Should remain unauthenticated
        XCTAssertFalse(manager.isAuthenticated)
        XCTAssertNil(manager.userDID)
        XCTAssertNil(manager.userHandle)
    }

    // MARK: - Sign In Tests

    @MainActor
    func testSignIn_throwsNotImplemented() async {
        // This test documents expected behavior for sign in
        // Will be updated once OAuth is fully implemented
        do {
            try await sut.signIn()
            // If we get here, sign-in succeeded (good!)
            // For now, we expect notImplemented
            XCTFail("Expected notImplemented error during initial development")
        } catch AuthError.notImplemented {
            // Expected during development
        } catch {
            // Other errors are acceptable once OAuth is implemented
        }
    }

    // MARK: - Future Tests (will be enabled as features are implemented)

    /*
    @MainActor
    func testSignIn_withValidCredentials_setsAuthenticated() async throws {
        // Given: Valid Bluesky account

        // When: Sign in completes
        try await sut.signIn()

        // Then: Should be authenticated
        XCTAssertTrue(sut.isAuthenticated)
        XCTAssertNotNil(sut.userDID)
        XCTAssertNotNil(sut.userHandle)
    }

    @MainActor
    func testSignIn_storesTokensInKeychain() async throws {
        // When: Sign in completes
        try await sut.signIn()

        // Then: Tokens should be stored
        XCTAssertNotNil(KeychainHelper.loadString(forKey: .accessToken))
        XCTAssertNotNil(KeychainHelper.loadString(forKey: .refreshToken))
    }

    @MainActor
    func testSignIn_whenCancelled_throwsUserCancelled() async {
        // When: User cancels OAuth flow
        // Then: Should throw userCancelled error
    }

    @MainActor
    func testRefreshToken_withValidRefreshToken_updatesAccessToken() async throws {
        // Given: Authenticated with expiring access token

        // When: Refresh token
        try await sut.refreshTokenIfNeeded()

        // Then: New access token should be stored
    }

    @MainActor
    func testRefreshToken_withInvalidRefreshToken_throwsError() async {
        // Given: Invalid refresh token

        // When: Attempt refresh
        // Then: Should throw error
    }
    */
}
