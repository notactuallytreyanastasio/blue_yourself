# Interactions Feature Design

## Overview

This document describes the implementation of post interactions (likes and reposts) for blue_yourself on watchOS.

## API Integration

### Like a Post

**Endpoint:** `POST /xrpc/com.atproto.repo.createRecord`

**Request Body:**
```json
{
  "repo": "<user DID>",
  "collection": "app.bsky.feed.like",
  "record": {
    "$type": "app.bsky.feed.like",
    "subject": {
      "uri": "<post AT URI>",
      "cid": "<post CID>"
    },
    "createdAt": "<ISO8601 timestamp>"
  }
}
```

**Response:** Returns the record URI (used for unlike)
```json
{
  "uri": "at://did:plc:user/app.bsky.feed.like/rkey",
  "cid": "<record CID>"
}
```

### Unlike a Post

**Endpoint:** `POST /xrpc/com.atproto.repo.deleteRecord`

**Request Body:**
```json
{
  "repo": "<user DID>",
  "collection": "app.bsky.feed.like",
  "rkey": "<record key from like URI>"
}
```

### Repost a Post

**Endpoint:** `POST /xrpc/com.atproto.repo.createRecord`

**Request Body:**
```json
{
  "repo": "<user DID>",
  "collection": "app.bsky.feed.repost",
  "record": {
    "$type": "app.bsky.feed.repost",
    "subject": {
      "uri": "<post AT URI>",
      "cid": "<post CID>"
    },
    "createdAt": "<ISO8601 timestamp>"
  }
}
```

### Unrepost a Post

**Endpoint:** `POST /xrpc/com.atproto.repo.deleteRecord`

**Request Body:**
```json
{
  "repo": "<user DID>",
  "collection": "app.bsky.feed.repost",
  "rkey": "<record key from repost URI>"
}
```

## Architecture

### InteractionService

```swift
actor InteractionService {
    static let shared = InteractionService()

    /// Likes a post. Returns the like record URI.
    func likePost(uri: String, cid: String) async throws -> String

    /// Unlikes a post using the like record URI.
    func unlikePost(likeURI: String) async throws

    /// Reposts a post. Returns the repost record URI.
    func repostPost(uri: String, cid: String) async throws -> String

    /// Unreposts a post using the repost record URI.
    func unrepostPost(repostURI: String) async throws
}
```

### Data Flow

```
┌────────────────┐    ┌────────────────────┐    ┌──────────────┐
│    PostRow     │───▶│ InteractionService │───▶│  Bluesky API │
│  (tap heart)   │    │   (optimistic UI)  │    │              │
└────────────────┘    └────────────────────┘    └──────────────┘
        │                      │                       │
        ▼                      ▼                       ▼
┌────────────────┐    ┌────────────────────┐    ┌──────────────┐
│ UI updates     │◀───│  Update Post model │◀───│   Response   │
│ immediately    │    │  with new like URI │    │   (or error) │
└────────────────┘    └────────────────────┘    └──────────────┘
```

## UI Integration

### PostRow Buttons

The engagement counts in PostRow become interactive:

```
┌─────────────────────────────────────┐
│ ● Alice                       2h    │
│   @alice.bsky.social                │
├─────────────────────────────────────┤
│ Great day at the park today!        │
│ The weather is perfect...           │
├─────────────────────────────────────┤
│ [♡ 12]   [↻ 3]   💬 5              │
│  ↑ tap    ↑ tap                     │
└─────────────────────────────────────┘
```

**Like Button:**
- Tap to toggle like state
- Heart fills (red) when liked
- Count updates immediately (optimistic UI)

**Repost Button:**
- Tap to toggle repost state
- Icon fills (green) when reposted
- Count updates immediately

### Visual Feedback

```swift
// Not liked
Image(systemName: "heart")
    .foregroundColor(.secondary)

// Liked (filled, red)
Image(systemName: "heart.fill")
    .foregroundColor(.red)

// Not reposted
Image(systemName: "arrow.2.squarepath")
    .foregroundColor(.secondary)

// Reposted (green)
Image(systemName: "arrow.2.squarepath")
    .foregroundColor(.green)
```

### Haptic Feedback

```swift
// Success haptic on interaction
WKInterfaceDevice.current().play(.success)

// Error haptic if API fails
WKInterfaceDevice.current().play(.failure)
```

## Optimistic UI

### Strategy

1. **Immediately update UI** when user taps
2. **Send API request** in background
3. **On success:** Keep the optimistic state
4. **On failure:** Revert to previous state, show error haptic

### Implementation

```swift
// In PostRow or ViewModel
func toggleLike() async {
    // Optimistic update
    let wasLiked = post.viewer?.liked ?? false
    post.viewer?.like = wasLiked ? nil : "pending"
    post.likeCount += wasLiked ? -1 : 1

    do {
        if wasLiked {
            try await InteractionService.shared.unlikePost(likeURI: post.viewer!.like!)
            post.viewer?.like = nil
        } else {
            let likeURI = try await InteractionService.shared.likePost(uri: post.uri, cid: post.cid)
            post.viewer?.like = likeURI
        }
        WKInterfaceDevice.current().play(.success)
    } catch {
        // Revert on failure
        post.viewer?.like = wasLiked ? "reverted" : nil
        post.likeCount += wasLiked ? 1 : -1
        WKInterfaceDevice.current().play(.failure)
    }
}
```

## Error Handling

### Network Errors
- Show error haptic
- Revert optimistic update
- No alert (too disruptive on watch)

### Rate Limiting
- Show error haptic
- Revert optimistic update
- Log for debugging

### Auth Errors
- Prompt user to re-auth on iPhone
- Clear interaction state

## Testing

### Unit Tests (InteractionServiceTests)

```swift
func testLikePost_sendsCorrectRequest()
func testLikePost_returnsRecordURI()
func testUnlikePost_deletesRecord()
func testRepostPost_sendsCorrectRequest()
func testRepostPost_returnsRecordURI()
func testUnrepostPost_deletesRecord()
func testLikePost_withNetworkError_throws()
func testLikePost_withAuthError_throwsUnauthorized()
```

### Integration Tests
- Like/unlike round trip
- Repost/unrepost round trip
- Optimistic UI reversion on error

## Files

| File | Purpose |
|------|---------|
| `BlueYourselfWatch/Services/InteractionService.swift` | Like/repost API calls |
| `BlueYourselfWatch/Views/PostRow.swift` | Interactive buttons |
| `BlueYourselfWatchTests/InteractionServiceTests.swift` | Service tests |

## API Rate Limits

| Action | Limit |
|--------|-------|
| Like | 3000/5min |
| Repost | 3000/5min |

Both are well within normal usage patterns for a watch app.

## Dependencies

- Access token from AuthSyncManager
- User DID from AuthSyncManager
- Post URI and CID from Post model
