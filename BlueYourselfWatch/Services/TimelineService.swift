import Foundation

/// Fetches the user's timeline feed from Bluesky.
/// Uses ATProtoKit under the hood (to be implemented).
actor TimelineService {
    static let shared = TimelineService()

    private let pageSize = 20
    private var cachedPosts: [Post] = []
    private var cacheTimestamp: Date?
    private let cacheMaxAge: TimeInterval = 300 // 5 minutes

    struct TimelineResult {
        let posts: [Post]
        let cursor: String?
    }

    /// Fetches the user's following timeline.
    /// - Parameter cursor: Pagination cursor for fetching next page. Pass nil for first page.
    /// - Returns: TimelineResult with posts and optional cursor for next page.
    func getTimeline(cursor: String?) async throws -> TimelineResult {
        // Return cached posts if available and not fetching next page
        if cursor == nil, let cached = cachedPosts, !cached.isEmpty,
           let timestamp = cacheTimestamp, Date().timeIntervalSince(timestamp) < cacheMaxAge {
            return TimelineResult(posts: cached, cursor: "has_more") // TODO: store actual cursor
        }

        // TODO: Implement actual API call using ATProtoKit
        // For now, return mock data
        try await Task.sleep(nanoseconds: 500_000_000) // Simulate network delay

        let mockPosts = generateMockPosts(count: pageSize, offset: cursor != nil ? 20 : 0)

        if cursor == nil {
            cachedPosts = mockPosts
            cacheTimestamp = Date()
        }

        return TimelineResult(
            posts: mockPosts,
            cursor: mockPosts.count >= pageSize ? "next_cursor" : nil
        )
    }

    /// Clears the cached timeline.
    func clearCache() {
        cachedPosts = []
        cacheTimestamp = nil
    }

    // MARK: - Mock Data (to be replaced with real API)

    private func generateMockPosts(count: Int, offset: Int) -> [Post] {
        (0..<count).map { index in
            let i = offset + index
            return Post(
                uri: "at://did:plc:mock\(i)/app.bsky.feed.post/post\(i)",
                cid: "bafyreimock\(i)",
                author: Author(
                    did: "did:plc:mock\(i % 5)",
                    handle: ["alice.bsky.social", "bob.bsky.social", "carol.bsky.social", "dave.bsky.social", "eve.bsky.social"][i % 5],
                    displayName: ["Alice", "Bob", "Carol", "Dave", "Eve"][i % 5],
                    avatar: nil,
                    description: "Mock user \(i % 5)",
                    followersCount: 100 + i * 10,
                    followsCount: 50 + i * 5,
                    postsCount: 25 + i * 2
                ),
                text: mockTexts[i % mockTexts.count],
                createdAt: Date().addingTimeInterval(-Double(i * 3600)),
                indexedAt: Date().addingTimeInterval(-Double(i * 3600)),
                likeCount: Int.random(in: 0...100),
                replyCount: Int.random(in: 0...20),
                repostCount: Int.random(in: 0...30),
                quoteCount: Int.random(in: 0...5),
                viewer: ViewerState(like: nil, repost: nil),
                embed: nil
            )
        }
    }

    private let mockTexts = [
        "Just got my Apple Watch! Can't wait to try blue_yourself on it.",
        "The weather is beautiful today. Perfect for a walk.",
        "Working on a new project. Exciting times ahead!",
        "Just finished reading a great book. Highly recommend it.",
        "Coffee and code - the perfect combination.",
        "Anyone else excited about the new SwiftUI features?",
        "Debugging is like being a detective in a crime movie where you're also the murderer.",
        "Sometimes the best code is the code you don't write.",
        "Learning something new every day. That's the goal.",
        "Happy Friday everyone! What are your weekend plans?"
    ]
}
