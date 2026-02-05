import XCTest
@testable import BlueYourself

/// Tests for KeychainHelper secure storage.
final class KeychainHelperTests: XCTestCase {

    override func setUp() {
        super.setUp()
        KeychainHelper.clearAll()
    }

    override func tearDown() {
        KeychainHelper.clearAll()
        super.tearDown()
    }

    // MARK: - Save Tests

    func testSave_string_succeeds() {
        let result = KeychainHelper.save("test_value", forKey: .accessToken)
        XCTAssertTrue(result, "Should successfully save string to Keychain")
    }

    func testSave_data_succeeds() {
        let data = "test_data".data(using: .utf8)!
        let result = KeychainHelper.save(data, forKey: .refreshToken)
        XCTAssertTrue(result, "Should successfully save data to Keychain")
    }

    func testSave_overwritesExistingValue() {
        // Given: Existing value
        KeychainHelper.save("original", forKey: .accessToken)

        // When: Save new value
        KeychainHelper.save("updated", forKey: .accessToken)

        // Then: Should have new value
        let loaded = KeychainHelper.loadString(forKey: .accessToken)
        XCTAssertEqual(loaded, "updated")
    }

    // MARK: - Load Tests

    func testLoadString_withExistingValue_returnsValue() {
        // Given: Saved value
        KeychainHelper.save("test_token", forKey: .accessToken)

        // When: Load
        let loaded = KeychainHelper.loadString(forKey: .accessToken)

        // Then: Should return saved value
        XCTAssertEqual(loaded, "test_token")
    }

    func testLoadString_withNoValue_returnsNil() {
        let loaded = KeychainHelper.loadString(forKey: .accessToken)
        XCTAssertNil(loaded)
    }

    func testLoadData_withExistingValue_returnsData() {
        // Given: Saved data
        let originalData = "test_data".data(using: .utf8)!
        KeychainHelper.save(originalData, forKey: .dpopPrivateKey)

        // When: Load
        let loaded = KeychainHelper.loadData(forKey: .dpopPrivateKey)

        // Then: Should return saved data
        XCTAssertEqual(loaded, originalData)
    }

    // MARK: - Delete Tests

    func testDelete_withExistingValue_removesValue() {
        // Given: Saved value
        KeychainHelper.save("to_delete", forKey: .accessToken)

        // When: Delete
        let result = KeychainHelper.delete(.accessToken)

        // Then: Should succeed and value should be gone
        XCTAssertTrue(result)
        XCTAssertNil(KeychainHelper.loadString(forKey: .accessToken))
    }

    func testDelete_withNoValue_succeeds() {
        // Deleting non-existent key should not fail
        let result = KeychainHelper.delete(.accessToken)
        XCTAssertTrue(result)
    }

    // MARK: - Clear All Tests

    func testClearAll_removesAllValues() {
        // Given: Multiple saved values
        KeychainHelper.save("token1", forKey: .accessToken)
        KeychainHelper.save("token2", forKey: .refreshToken)
        KeychainHelper.save("did:plc:test", forKey: .userDID)
        KeychainHelper.save("test.bsky.social", forKey: .userHandle)

        // When: Clear all
        KeychainHelper.clearAll()

        // Then: All values should be nil
        XCTAssertNil(KeychainHelper.loadString(forKey: .accessToken))
        XCTAssertNil(KeychainHelper.loadString(forKey: .refreshToken))
        XCTAssertNil(KeychainHelper.loadString(forKey: .userDID))
        XCTAssertNil(KeychainHelper.loadString(forKey: .userHandle))
    }

    // MARK: - Key Isolation Tests

    func testKeys_areIsolated() {
        // Given: Save different values to different keys
        KeychainHelper.save("access", forKey: .accessToken)
        KeychainHelper.save("refresh", forKey: .refreshToken)

        // Then: Each key should return its own value
        XCTAssertEqual(KeychainHelper.loadString(forKey: .accessToken), "access")
        XCTAssertEqual(KeychainHelper.loadString(forKey: .refreshToken), "refresh")
    }
}
