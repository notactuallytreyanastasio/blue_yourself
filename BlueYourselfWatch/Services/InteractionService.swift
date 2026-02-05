import Foundation
#if os(watchOS)
import WatchKit
#endif

/// Handles post interactions (likes and reposts) with the Bluesky API.
/// Uses direct API calls with tokens synced from iOS via WatchConnectivity.
actor InteractionService {
    static let shared = InteractionService()

    private let baseURL = "https://bsky.social"

    // MARK: - Like

    /// Likes a post.
    /// - Parameters:
    ///   - uri: The AT URI of the post to like
    ///   - cid: The CID of the post to like
    /// - Returns: The URI of the created like record (used for unlike)
    func likePost(uri: String, cid: String) async throws -> String {
        let authManager = AuthSyncManager.shared
        guard authManager.isAuthenticated,
              let accessToken = authManager.accessToken,
              let userDID = authManager.userDID else {
            throw InteractionError.notAuthenticated
        }

        let record = LikeRecord(
            type: "app.bsky.feed.like",
            subject: RecordSubject(uri: uri, cid: cid),
            createdAt: ISO8601DateFormatter().string(from: Date())
        )

        let request = CreateRecordRequest(
            repo: userDID,
            collection: "app.bsky.feed.like",
            record: record
        )

        let response: CreateRecordResponse = try await sendRequest(
            endpoint: "/xrpc/com.atproto.repo.createRecord",
            method: "POST",
            body: request,
            accessToken: accessToken
        )

        return response.uri
    }

    /// Unlikes a post.
    /// - Parameter likeURI: The URI of the like record to delete
    func unlikePost(likeURI: String) async throws {
        let authManager = AuthSyncManager.shared
        guard authManager.isAuthenticated,
              let accessToken = authManager.accessToken,
              let userDID = authManager.userDID else {
            throw InteractionError.notAuthenticated
        }

        // Extract rkey from like URI: at://did:plc:xxx/app.bsky.feed.like/rkey
        guard let rkey = likeURI.split(separator: "/").last.map(String.init) else {
            throw InteractionError.invalidURI
        }

        let request = DeleteRecordRequest(
            repo: userDID,
            collection: "app.bsky.feed.like",
            rkey: rkey
        )

        try await sendRequest(
            endpoint: "/xrpc/com.atproto.repo.deleteRecord",
            method: "POST",
            body: request,
            accessToken: accessToken
        )
    }

    // MARK: - Repost

    /// Reposts a post.
    /// - Parameters:
    ///   - uri: The AT URI of the post to repost
    ///   - cid: The CID of the post to repost
    /// - Returns: The URI of the created repost record (used for unrepost)
    func repostPost(uri: String, cid: String) async throws -> String {
        let authManager = AuthSyncManager.shared
        guard authManager.isAuthenticated,
              let accessToken = authManager.accessToken,
              let userDID = authManager.userDID else {
            throw InteractionError.notAuthenticated
        }

        let record = RepostRecord(
            type: "app.bsky.feed.repost",
            subject: RecordSubject(uri: uri, cid: cid),
            createdAt: ISO8601DateFormatter().string(from: Date())
        )

        let request = CreateRecordRequest(
            repo: userDID,
            collection: "app.bsky.feed.repost",
            record: record
        )

        let response: CreateRecordResponse = try await sendRequest(
            endpoint: "/xrpc/com.atproto.repo.createRecord",
            method: "POST",
            body: request,
            accessToken: accessToken
        )

        return response.uri
    }

    /// Unreposts a post.
    /// - Parameter repostURI: The URI of the repost record to delete
    func unrepostPost(repostURI: String) async throws {
        let authManager = AuthSyncManager.shared
        guard authManager.isAuthenticated,
              let accessToken = authManager.accessToken,
              let userDID = authManager.userDID else {
            throw InteractionError.notAuthenticated
        }

        // Extract rkey from repost URI: at://did:plc:xxx/app.bsky.feed.repost/rkey
        guard let rkey = repostURI.split(separator: "/").last.map(String.init) else {
            throw InteractionError.invalidURI
        }

        let request = DeleteRecordRequest(
            repo: userDID,
            collection: "app.bsky.feed.repost",
            rkey: rkey
        )

        try await sendRequest(
            endpoint: "/xrpc/com.atproto.repo.deleteRecord",
            method: "POST",
            body: request,
            accessToken: accessToken
        )
    }

    // MARK: - Private Helpers

    private func sendRequest<T: Encodable, R: Decodable>(
        endpoint: String,
        method: String,
        body: T,
        accessToken: String
    ) async throws -> R {
        guard let url = URL(string: "\(baseURL)\(endpoint)") else {
            throw InteractionError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

        let encoder = JSONEncoder()
        request.httpBody = try encoder.encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw InteractionError.invalidResponse
        }

        switch httpResponse.statusCode {
        case 200:
            let decoder = JSONDecoder()
            return try decoder.decode(R.self, from: data)
        case 401:
            throw InteractionError.unauthorized
        case 429:
            throw InteractionError.rateLimited
        default:
            throw InteractionError.serverError(httpResponse.statusCode)
        }
    }

    private func sendRequest<T: Encodable>(
        endpoint: String,
        method: String,
        body: T,
        accessToken: String
    ) async throws -> Void {
        guard let url = URL(string: "\(baseURL)\(endpoint)") else {
            throw InteractionError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

        let encoder = JSONEncoder()
        request.httpBody = try encoder.encode(body)

        let (_, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw InteractionError.invalidResponse
        }

        switch httpResponse.statusCode {
        case 200:
            return
        case 401:
            throw InteractionError.unauthorized
        case 429:
            throw InteractionError.rateLimited
        default:
            throw InteractionError.serverError(httpResponse.statusCode)
        }
    }
}

// MARK: - Errors

enum InteractionError: LocalizedError {
    case notAuthenticated
    case invalidURL
    case invalidURI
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
        case .invalidURI:
            return "Invalid record URI"
        case .invalidResponse:
            return "Invalid server response"
        case .unauthorized:
            return "Session expired"
        case .rateLimited:
            return "Too many requests"
        case .serverError(let code):
            return "Server error (\(code))"
        }
    }
}

// MARK: - Request/Response Types

private struct CreateRecordRequest<T: Encodable>: Encodable {
    let repo: String
    let collection: String
    let record: T
}

private struct DeleteRecordRequest: Encodable {
    let repo: String
    let collection: String
    let rkey: String
}

private struct CreateRecordResponse: Decodable {
    let uri: String
    let cid: String
}

private struct RecordSubject: Encodable {
    let uri: String
    let cid: String
}

private struct LikeRecord: Encodable {
    let type: String
    let subject: RecordSubject
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case type = "$type"
        case subject
        case createdAt
    }
}

private struct RepostRecord: Encodable {
    let type: String
    let subject: RecordSubject
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case type = "$type"
        case subject
        case createdAt
    }
}

// MARK: - Haptic Feedback Helper

#if os(watchOS)
extension InteractionService {
    /// Play success haptic
    nonisolated func playSuccessHaptic() {
        WKInterfaceDevice.current().play(.success)
    }

    /// Play failure haptic
    nonisolated func playFailureHaptic() {
        WKInterfaceDevice.current().play(.failure)
    }
}
#endif
