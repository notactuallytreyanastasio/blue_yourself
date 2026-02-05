import Foundation

/// Fetches the user's timeline feed from Bluesky.
/// Uses direct API calls with tokens synced from iOS via WatchConnectivity.
actor TimelineService {
    static let shared = TimelineService()

    private let pageSize = 20
    private var cachedPosts: [Post] = []
    private var cacheTimestamp: Date?
    private let cacheMaxAge: TimeInterval = 300 // 5 minutes
    private let baseURL = "https://bsky.social"

    struct TimelineResult {
        let posts: [Post]
        let cursor: String?
    }

    /// Fetches the user's following timeline.
    /// - Parameter cursor: Pagination cursor for fetching next page. Pass nil for first page.
    /// - Returns: TimelineResult with posts and optional cursor for next page.
    func getTimeline(cursor: String?) async throws -> TimelineResult {
        // Return cached posts if available and not fetching next page
        if cursor == nil, !cachedPosts.isEmpty,
           let timestamp = cacheTimestamp, Date().timeIntervalSince(timestamp) < cacheMaxAge {
            return TimelineResult(posts: cachedPosts, cursor: "has_more")
        }

        // Get access token from AuthSyncManager
        let authManager = AuthSyncManager.shared
        guard authManager.isAuthenticated,
              let accessToken = authManager.accessToken else {
            throw TimelineError.notAuthenticated
        }

        // Build request URL
        var urlComponents = URLComponents(string: "\(baseURL)/xrpc/app.bsky.feed.getTimeline")!
        var queryItems: [URLQueryItem] = [
            URLQueryItem(name: "limit", value: "\(pageSize)")
        ]
        if let cursor = cursor {
            queryItems.append(URLQueryItem(name: "cursor", value: cursor))
        }
        urlComponents.queryItems = queryItems

        guard let url = urlComponents.url else {
            throw TimelineError.invalidURL
        }

        // Create request
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

        // Make request
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw TimelineError.invalidResponse
        }

        switch httpResponse.statusCode {
        case 200:
            break
        case 401:
            throw TimelineError.unauthorized
        case 429:
            throw TimelineError.rateLimited
        default:
            throw TimelineError.serverError(httpResponse.statusCode)
        }

        // Decode response
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let timelineResponse = try decoder.decode(TimelineResponse.self, from: data)

        // Map to our Post model
        let posts = timelineResponse.feed.compactMap { feedItem -> Post? in
            mapFeedViewPost(feedItem)
        }

        // Update cache for first page
        if cursor == nil {
            cachedPosts = posts
            cacheTimestamp = Date()
        }

        return TimelineResult(
            posts: posts,
            cursor: timelineResponse.cursor
        )
    }

    /// Clears the cached timeline.
    func clearCache() {
        cachedPosts = []
        cacheTimestamp = nil
    }

    // MARK: - Response Mapping

    private func mapFeedViewPost(_ feedItem: FeedViewPost) -> Post? {
        let postView = feedItem.post

        // Extract text from record
        let text = postView.record.text ?? ""

        // Map author
        let author = Author(
            did: postView.author.did,
            handle: postView.author.handle,
            displayName: postView.author.displayName,
            avatar: postView.author.avatar,
            description: nil,
            followersCount: nil,
            followsCount: nil,
            postsCount: nil
        )

        // Map viewer state
        let viewer = ViewerState(
            like: postView.viewer?.like,
            repost: postView.viewer?.repost
        )

        // Map embed (images only for now)
        var embed: Embed? = nil
        if let embedData = postView.embed {
            embed = mapEmbed(embedData)
        }

        return Post(
            uri: postView.uri,
            cid: postView.cid,
            author: author,
            text: text,
            createdAt: postView.record.createdAt ?? postView.indexedAt,
            indexedAt: postView.indexedAt,
            likeCount: postView.likeCount ?? 0,
            replyCount: postView.replyCount ?? 0,
            repostCount: postView.repostCount ?? 0,
            quoteCount: postView.quoteCount ?? 0,
            viewer: viewer,
            embed: embed
        )
    }

    private func mapEmbed(_ embedData: EmbedView) -> Embed? {
        switch embedData {
        case .images(let imagesView):
            let images = imagesView.images.map { img in
                EmbedImage(
                    thumb: img.thumb,
                    fullsize: img.fullsize,
                    alt: img.alt,
                    aspectRatio: nil
                )
            }
            return .images(images)
        case .external(let externalView):
            return .external(EmbedExternal(
                uri: externalView.external.uri,
                title: externalView.external.title,
                description: externalView.external.description,
                thumb: externalView.external.thumb
            ))
        case .unknown:
            return nil
        }
    }
}

// MARK: - Errors

enum TimelineError: LocalizedError {
    case notAuthenticated
    case invalidURL
    case invalidResponse
    case unauthorized
    case rateLimited
    case serverError(Int)

    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "Please sign in on your iPhone"
        case .invalidURL:
            return "Invalid request URL"
        case .invalidResponse:
            return "Invalid server response"
        case .unauthorized:
            return "Session expired. Please sign in again on your iPhone"
        case .rateLimited:
            return "Too many requests. Please try again later"
        case .serverError(let code):
            return "Server error (\(code))"
        }
    }
}

// MARK: - API Response Types

private struct TimelineResponse: Decodable {
    let cursor: String?
    let feed: [FeedViewPost]
}

private struct FeedViewPost: Decodable {
    let post: PostView
    let reply: ReplyRef?
    let reason: RepostReason?
}

private struct PostView: Decodable {
    let uri: String
    let cid: String
    let author: AuthorView
    let record: PostRecord
    let embed: EmbedView?
    let replyCount: Int?
    let repostCount: Int?
    let likeCount: Int?
    let quoteCount: Int?
    let indexedAt: Date
    let viewer: ViewerStateView?
}

private struct AuthorView: Decodable {
    let did: String
    let handle: String
    let displayName: String?
    let avatar: String?
}

private struct PostRecord: Decodable {
    let text: String?
    let createdAt: Date?

    enum CodingKeys: String, CodingKey {
        case text
        case createdAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.text = try container.decodeIfPresent(String.self, forKey: .text)

        // Handle flexible date format
        if let dateString = try container.decodeIfPresent(String.self, forKey: .createdAt) {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            self.createdAt = formatter.date(from: dateString) ?? Date()
        } else {
            self.createdAt = nil
        }
    }
}

private struct ViewerStateView: Decodable {
    let like: String?
    let repost: String?
}

private struct ReplyRef: Decodable {
    let root: PostView?
    let parent: PostView?
}

private struct RepostReason: Decodable {
    let by: AuthorView
    let indexedAt: Date
}

private enum EmbedView: Decodable {
    case images(ImagesView)
    case external(ExternalView)
    case unknown

    enum CodingKeys: String, CodingKey {
        case type = "$type"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decodeIfPresent(String.self, forKey: .type)

        switch type {
        case "app.bsky.embed.images#view":
            self = .images(try ImagesView(from: decoder))
        case "app.bsky.embed.external#view":
            self = .external(try ExternalView(from: decoder))
        default:
            self = .unknown
        }
    }
}

private struct ImagesView: Decodable {
    let images: [ImageView]
}

private struct ImageView: Decodable {
    let thumb: String
    let fullsize: String
    let alt: String
}

private struct ExternalView: Decodable {
    let external: ExternalData
}

private struct ExternalData: Decodable {
    let uri: String
    let title: String
    let description: String
    let thumb: String?
}
