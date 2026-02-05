import XCTest
@testable import BlueYourselfWatch

/// Tests for the TimelineService.
/// Following TDD: these tests define expected behavior.
final class TimelineServiceTests: XCTestCase {

    // MARK: - getTimeline Tests

    func testGetTimeline_returnsPostsArray() async throws {
        let result = try await TimelineService.shared.getTimeline(cursor: nil)
        XCTAssertFalse(result.posts.isEmpty, "Should return posts")
    }

    func testGetTimeline_returnsPaginationCursor() async throws {
        let result = try await TimelineService.shared.getTimeline(cursor: nil)
        // If there are more posts, cursor should be non-nil
        if result.posts.count >= 20 {
            XCTAssertNotNil(result.cursor, "Should return cursor when more posts available")
        }
    }

    func testGetTimeline_withCursor_returnsDifferentPosts() async throws {
        let firstPage = try await TimelineService.shared.getTimeline(cursor: nil)
        guard let cursor = firstPage.cursor else {
            XCTSkip("No cursor available for pagination test")
            return
        }

        let secondPage = try await TimelineService.shared.getTimeline(cursor: cursor)

        // URIs should be different between pages
        let firstPageURIs = Set(firstPage.posts.map(\.uri))
        let secondPageURIs = Set(secondPage.posts.map(\.uri))

        XCTAssertTrue(firstPageURIs.isDisjoint(with: secondPageURIs),
                      "Second page should have different posts than first page")
    }

    func testGetTimeline_postsHaveRequiredFields() async throws {
        let result = try await TimelineService.shared.getTimeline(cursor: nil)

        for post in result.posts {
            XCTAssertFalse(post.uri.isEmpty, "Post should have URI")
            XCTAssertFalse(post.cid.isEmpty, "Post should have CID")
            XCTAssertFalse(post.author.handle.isEmpty, "Post should have author handle")
            XCTAssertFalse(post.text.isEmpty, "Post should have text")
        }
    }

    // MARK: - Cache Tests

    func testClearCache_removesStoredPosts() async throws {
        // First load to populate cache
        _ = try await TimelineService.shared.getTimeline(cursor: nil)

        // Clear cache
        await TimelineService.shared.clearCache()

        // This is a bit tricky to test without internal state access
        // For now, just verify it doesn't crash
    }

    // TODO: Add integration tests with real API once implemented
    // - testGetTimeline_withValidAuth_fetchesRealPosts()
    // - testGetTimeline_withExpiredAuth_throwsUnauthorized()
    // - testGetTimeline_withNetworkError_throwsError()
    // - testGetTimeline_usesCacheWhenFresh()
}
