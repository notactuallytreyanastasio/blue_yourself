import XCTest
@testable import BlueYourself

/// Tests for the Post model and related types.
final class PostModelTests: XCTestCase {

    // MARK: - Post Tests

    func testPost_idIsUri() {
        let post = Post.preview
        XCTAssertEqual(post.id, post.uri, "Post ID should be its URI")
    }

    func testPost_relativeTimestamp_now() {
        let post = createPost(indexedAt: Date())
        XCTAssertEqual(post.relativeTimestamp, "now")
    }

    func testPost_relativeTimestamp_minutes() {
        let post = createPost(indexedAt: Date().addingTimeInterval(-120)) // 2 minutes ago
        XCTAssertEqual(post.relativeTimestamp, "2m")
    }

    func testPost_relativeTimestamp_hours() {
        let post = createPost(indexedAt: Date().addingTimeInterval(-7200)) // 2 hours ago
        XCTAssertEqual(post.relativeTimestamp, "2h")
    }

    func testPost_relativeTimestamp_days() {
        let post = createPost(indexedAt: Date().addingTimeInterval(-172800)) // 2 days ago
        XCTAssertEqual(post.relativeTimestamp, "2d")
    }

    // MARK: - Author Tests

    func testAuthor_avatarURL_withValidURL() {
        let author = Author(
            did: "did:plc:test",
            handle: "test.bsky.social",
            displayName: "Test",
            avatar: "https://example.com/avatar.jpg",
            description: nil,
            followersCount: nil,
            followsCount: nil,
            postsCount: nil
        )
        XCTAssertNotNil(author.avatarURL)
        XCTAssertEqual(author.avatarURL?.absoluteString, "https://example.com/avatar.jpg")
    }

    func testAuthor_avatarURL_withNilAvatar() {
        let author = Author(
            did: "did:plc:test",
            handle: "test.bsky.social",
            displayName: "Test",
            avatar: nil,
            description: nil,
            followersCount: nil,
            followsCount: nil,
            postsCount: nil
        )
        XCTAssertNil(author.avatarURL)
    }

    // MARK: - ViewerState Tests

    func testViewerState_liked_whenLikeExists() {
        let state = ViewerState(like: "at://did/like/123", repost: nil)
        XCTAssertTrue(state.liked)
        XCTAssertFalse(state.reposted)
    }

    func testViewerState_reposted_whenRepostExists() {
        let state = ViewerState(like: nil, repost: "at://did/repost/456")
        XCTAssertFalse(state.liked)
        XCTAssertTrue(state.reposted)
    }

    func testViewerState_neitherLikedNorReposted() {
        let state = ViewerState(like: nil, repost: nil)
        XCTAssertFalse(state.liked)
        XCTAssertFalse(state.reposted)
    }

    // MARK: - Embed Tests

    func testEmbedImage_thumbURL_valid() {
        let image = EmbedImage(
            thumb: "https://example.com/thumb.jpg",
            fullsize: "https://example.com/full.jpg",
            alt: "Test image",
            aspectRatio: AspectRatio(width: 1080, height: 1920)
        )
        XCTAssertNotNil(image.thumbURL)
        XCTAssertNotNil(image.fullsizeURL)
    }

    // MARK: - Helpers

    private func createPost(indexedAt: Date) -> Post {
        Post(
            uri: "at://did:plc:test/app.bsky.feed.post/test",
            cid: "bafytest",
            author: Author(
                did: "did:plc:test",
                handle: "test.bsky.social",
                displayName: "Test",
                avatar: nil,
                description: nil,
                followersCount: nil,
                followsCount: nil,
                postsCount: nil
            ),
            text: "Test post",
            createdAt: indexedAt,
            indexedAt: indexedAt,
            likeCount: 0,
            replyCount: 0,
            repostCount: 0,
            quoteCount: 0,
            viewer: nil,
            embed: nil
        )
    }
}
