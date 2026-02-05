import Foundation

/// Represents a Bluesky post with author info and engagement metrics.
/// Conforms to PostView structure from app.bsky.feed.defs.
struct Post: Identifiable, Hashable, Codable {
    let uri: String
    let cid: String
    let author: Author
    let text: String
    let createdAt: Date
    let indexedAt: Date
    let likeCount: Int
    let replyCount: Int
    let repostCount: Int
    let quoteCount: Int
    let viewer: ViewerState?
    let embed: Embed?

    var id: String { uri }

    /// Returns a human-readable relative timestamp (e.g., "2h", "5m", "1d")
    var relativeTimestamp: String {
        let now = Date()
        let interval = now.timeIntervalSince(indexedAt)

        if interval < 60 {
            return "now"
        } else if interval < 3600 {
            return "\(Int(interval / 60))m"
        } else if interval < 86400 {
            return "\(Int(interval / 3600))h"
        } else if interval < 604800 {
            return "\(Int(interval / 86400))d"
        } else {
            let formatter = DateFormatter()
            formatter.dateFormat = "MMM d"
            return formatter.string(from: indexedAt)
        }
    }
}

/// Author profile information (ProfileViewBasic).
struct Author: Hashable, Codable {
    let did: String
    let handle: String
    let displayName: String?
    let avatar: String?
    let description: String?
    let followersCount: Int?
    let followsCount: Int?
    let postsCount: Int?

    var avatarURL: URL? {
        avatar.flatMap { URL(string: $0) }
    }
}

/// Viewer-specific state for a post (whether current user liked/reposted).
struct ViewerState: Hashable, Codable {
    let like: String?  // URI of like record if liked
    let repost: String?  // URI of repost record if reposted

    var liked: Bool { like != nil }
    var reposted: Bool { repost != nil }
}

/// Embedded content in a post (images, video, external link, quote).
indirect enum Embed: Hashable, Codable {
    case images([EmbedImage])
    case video(EmbedVideo)
    case external(EmbedExternal)
    case record(EmbedRecord)
    case recordWithMedia(EmbedRecordWithMedia)

    private enum CodingKeys: String, CodingKey {
        case type = "$type"
        case images, video, external, record
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)

        switch type {
        case "app.bsky.embed.images#view":
            let images = try container.decode([EmbedImage].self, forKey: .images)
            self = .images(images)
        case "app.bsky.embed.video#view":
            let video = try container.decode(EmbedVideo.self, forKey: .video)
            self = .video(video)
        case "app.bsky.embed.external#view":
            let external = try container.decode(EmbedExternal.self, forKey: .external)
            self = .external(external)
        case "app.bsky.embed.record#view":
            let record = try container.decode(EmbedRecord.self, forKey: .record)
            self = .record(record)
        default:
            // Unknown embed type - treat as external with placeholder
            self = .external(EmbedExternal(uri: "", title: "Unsupported embed", description: nil, thumb: nil))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .images(let images):
            try container.encode("app.bsky.embed.images#view", forKey: .type)
            try container.encode(images, forKey: .images)
        case .video(let video):
            try container.encode("app.bsky.embed.video#view", forKey: .type)
            try container.encode(video, forKey: .video)
        case .external(let external):
            try container.encode("app.bsky.embed.external#view", forKey: .type)
            try container.encode(external, forKey: .external)
        case .record(let record):
            try container.encode("app.bsky.embed.record#view", forKey: .type)
            try container.encode(record, forKey: .record)
        case .recordWithMedia:
            break // TODO
        }
    }
}

struct EmbedImage: Hashable, Codable {
    let thumb: String
    let fullsize: String
    let alt: String?
    let aspectRatio: AspectRatio?

    var thumbURL: URL? { URL(string: thumb) }
    var fullsizeURL: URL? { URL(string: fullsize) }
}

struct AspectRatio: Hashable, Codable {
    let width: Int
    let height: Int
}

struct EmbedVideo: Hashable, Codable {
    let thumbnail: String?
    let playlist: String?
    let alt: String?
}

struct EmbedExternal: Hashable, Codable {
    let uri: String
    let title: String
    let description: String?
    let thumb: String?

    var thumbURL: URL? { thumb.flatMap { URL(string: $0) } }
}

struct EmbedRecord: Hashable, Codable {
    let uri: String
    let cid: String
    let author: Author?
    let value: RecordValue?
}

struct RecordValue: Hashable, Codable {
    let text: String?
    let createdAt: String?
}

struct EmbedRecordWithMedia: Hashable, Codable {
    let record: EmbedRecord
    let media: Embed?
}

// MARK: - Preview Data

extension Post {
    static let preview = Post(
        uri: "at://did:plc:example/app.bsky.feed.post/abc123",
        cid: "bafyreiabc123",
        author: Author(
            did: "did:plc:example",
            handle: "example.bsky.social",
            displayName: "Example User",
            avatar: nil,
            description: "Just an example user for previews",
            followersCount: 100,
            followsCount: 50,
            postsCount: 25
        ),
        text: "Hello from blue_yourself! This is a sample post to show how posts look in the feed.",
        createdAt: Date().addingTimeInterval(-3600),
        indexedAt: Date().addingTimeInterval(-3600),
        likeCount: 42,
        replyCount: 5,
        repostCount: 12,
        quoteCount: 3,
        viewer: ViewerState(like: nil, repost: nil),
        embed: nil
    )
}
