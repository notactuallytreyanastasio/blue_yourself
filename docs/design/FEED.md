# Feed Feature Design

## Overview

The feed is the primary interface for blue_yourself on watchOS. It displays the user's chronological following timeline from Bluesky, optimized for the small Apple Watch screen.

## API Integration

### Endpoint

**Bluesky API:** `app.bsky.feed.getTimeline`

**ATProtoKit Method:**
```swift
func getTimeline(
    using algorithm: String? = nil,
    limit: Int? = 50,
    cursor: String? = nil
) async throws -> AppBskyLexicon.Feed.GetTimelineOutput
```

### Response Structure

```
GetTimelineOutput
├── cursor: String?           // Pagination token for next page
└── feed: [FeedViewPostDefinition]
    ├── post: PostViewDefinition
    │   ├── uri: String
    │   ├── cid: String
    │   ├── author: ProfileViewBasicDefinition
    │   │   ├── did: String
    │   │   ├── handle: String
    │   │   ├── displayName: String?
    │   │   └── avatar: String?
    │   ├── record: UnknownType  // Contains post text as FeedPost
    │   ├── embed: EmbedUnion?   // Images, video, external, quote
    │   ├── replyCount: Int?
    │   ├── repostCount: Int?
    │   ├── likeCount: Int?
    │   ├── quoteCount: Int?
    │   ├── indexedAt: Date
    │   └── viewer: ViewerStateDefinition?
    │       ├── like: String?    // URI of user's like (nil if not liked)
    │       └── repost: String?  // URI of user's repost (nil if not reposted)
    ├── reply: ReplyReferenceDefinition?  // Parent/root if this is a reply
    └── reason: ReasonUnion?              // Repost reason if applicable
```

### Post Text Extraction

The post text is stored in `record` as `UnknownType`. To extract:
```swift
// ATProtoKit provides FeedPost for post records
if let postRecord = try? JSONDecoder().decode(
    AppBskyLexicon.Feed.PostRecord.self,
    from: record.toJSON()
) {
    let text = postRecord.text  // Post content (max 300 chars)
}
```

## Architecture

### TimelineService

```
┌─────────────────────────────────────────────────────────────┐
│                     TimelineService                          │
├─────────────────────────────────────────────────────────────┤
│  Properties:                                                 │
│  - posts: [Post]           // Published, drives UI          │
│  - isLoading: Bool         // Loading state                 │
│  - cursor: String?         // For pagination                │
│  - cache: [Post]           // Local cache (20-50 posts)     │
│  - atProtoKit: ATProtoKit  // API client                    │
├─────────────────────────────────────────────────────────────┤
│  Methods:                                                    │
│  - fetchTimeline()         // Initial fetch                 │
│  - loadMore()              // Pagination                    │
│  - refresh()               // Pull-to-refresh               │
│  - clearCache()            // Sign-out cleanup              │
└─────────────────────────────────────────────────────────────┘
```

### Data Flow

```
┌──────────┐    ┌────────────────┐    ┌──────────────┐
│ FeedView │───▶│ TimelineService│───▶│  ATProtoKit  │
└──────────┘    └────────────────┘    └──────────────┘
     │                 │                     │
     │                 │                     │
     ▼                 ▼                     ▼
┌──────────┐    ┌────────────────┐    ┌──────────────┐
│ PostRow  │◀───│   Post Model   │◀───│ Bluesky API  │
└──────────┘    └────────────────┘    └──────────────┘
```

## Caching Strategy

### Cache Size
- **Primary cache:** 20 posts (visible on watch)
- **Extended cache:** Up to 50 posts (for offline use)

### Cache Behavior
1. On app launch: Show cached posts immediately, fetch fresh in background
2. On refresh: Replace cache with new posts
3. On pagination: Append to cache (trim if > 50)
4. On sign-out: Clear entire cache

### Storage
- Cache stored in memory during session
- Persist to UserDefaults for offline launch (optional, Phase 5)

## UI Components

### FeedView

Main container view for the timeline.

```swift
struct FeedView: View {
    @StateObject private var timelineService = TimelineService()

    var body: some View {
        List {
            ForEach(timelineService.posts) { post in
                NavigationLink(value: post) {
                    PostRow(post: post)
                }
            }

            // Load more trigger
            if timelineService.hasMore {
                ProgressView()
                    .onAppear { timelineService.loadMore() }
            }
        }
        .listStyle(.carousel)  // Watch-optimized scrolling
        .refreshable { await timelineService.refresh() }
    }
}
```

### PostRow

Individual post display optimized for watch.

```
┌─────────────────────────────────┐
│ ●  Display Name         2h     │  ← Avatar (16pt), name, time
│    @handle                     │
├─────────────────────────────────┤
│ Post text preview that spans   │  ← 2 lines max
│ up to two lines maximum...     │
├─────────────────────────────────┤
│ ♡ 12  ↻ 3  💬 5               │  ← Engagement (optional)
└─────────────────────────────────┘
```

**Design Constraints:**
- Avatar: 16x16pt (minimal, tap opens profile)
- Text: `.lineLimit(2)` with truncation
- Font: `.footnote` for text, `.caption2` for metadata
- Engagement: Show only if > 0, use SF Symbols

```swift
struct PostRow: View {
    let post: Post

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Header
            HStack {
                AsyncImage(url: post.author.avatarURL) { image in
                    image.resizable()
                } placeholder: {
                    Circle().fill(.secondary)
                }
                .frame(width: 16, height: 16)
                .clipShape(Circle())

                Text(post.author.displayName ?? post.author.handle)
                    .font(.footnote)
                    .fontWeight(.medium)
                    .lineLimit(1)

                Spacer()

                Text(post.relativeTimestamp)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            // Content
            Text(post.text)
                .font(.footnote)
                .lineLimit(2)

            // Engagement (optional)
            if post.hasEngagement {
                HStack(spacing: 12) {
                    if let likes = post.likeCount, likes > 0 {
                        Label("\(likes)", systemImage: "heart")
                    }
                    if let reposts = post.repostCount, reposts > 0 {
                        Label("\(reposts)", systemImage: "arrow.2.squarepath")
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
```

## Watch-Specific Optimizations

### Performance
- Use `.listStyle(.carousel)` for native watch scrolling feel
- Lazy load images with `AsyncImage`
- Limit initial fetch to 20 posts
- Defer avatar loading until row is visible

### Battery
- No background refresh (user-initiated only)
- Cache prevents unnecessary network calls
- Efficient image caching via system

### Layout
- 2-line text limit prevents scroll fatigue
- Minimal UI chrome maximizes content
- Large touch targets (entire row is tappable)

## Error Handling

### Network Errors
- Show cached content if available
- Display "Couldn't load feed" with retry button
- Subtle inline error (not blocking alert)

### Auth Errors
- 401/403: Prompt to re-authenticate on iPhone
- Clear cache on auth failure

### Empty States
- New user: "Follow people to see posts here"
- Network error: "Couldn't load. Pull to retry."

## Testing Strategy

### Unit Tests (TimelineServiceTests)

```swift
// Fetch tests
func testFetchTimeline_returnsPostsFromAPI()
func testFetchTimeline_withNetworkError_throwsError()
func testFetchTimeline_updatesLoadingState()

// Pagination tests
func testLoadMore_appendsToExistingPosts()
func testLoadMore_updatesCursor()
func testLoadMore_withNoCursor_doesNothing()

// Cache tests
func testRefresh_replacesCachedPosts()
func testClearCache_removesAllPosts()

// Mapping tests
func testMapFeedViewPost_convertsToPostModel()
func testMapFeedViewPost_extractsTextFromRecord()
```

### Integration Tests
- End-to-end timeline fetch with mocked API
- Pagination behavior
- Error recovery scenarios

### UI Tests (if feasible on watchOS)
- Pull-to-refresh gesture
- Scroll and load more
- Navigation to post detail

## API Limits

| Parameter | Limit | Recommendation |
|-----------|-------|----------------|
| limit | 1-100 | Use 20 for watch |
| Rate limit | 3000/5min | Well within bounds |
| Post text | 300 chars | Always truncate display |

## Dependencies

- **ATProtoKit**: Bluesky API client
- **SwiftUI**: UI framework
- **Combine**: For reactive updates (via @Published)

## Files

| File | Purpose |
|------|---------|
| `BlueYourselfWatch/Services/TimelineService.swift` | Feed fetching and caching |
| `BlueYourselfWatch/Views/FeedView.swift` | Main feed container |
| `BlueYourselfWatch/Views/PostRow.swift` | Individual post display |
| `BlueYourselfWatchTests/TimelineServiceTests.swift` | Service unit tests |
| `Shared/Models/Post.swift` | Post model (already created) |
