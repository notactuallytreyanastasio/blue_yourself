# blue_yourself - MVP Design Document

## Overview

**blue_yourself** is a Bluesky client for Apple Watch that lets you browse your following feed, like posts, repost, and view user profiles.

### Why "blue_yourself"?

- "Blue" = Bluesky
- "yourself" = personal, solo browsing experience
- Tagline: "Browse only (for now)" - acknowledging the read-first MVP

## Branding

| Element | Value |
|---------|-------|
| Primary Color | Light Sky Blue `#87CEEB` |
| Secondary Color | White `#FFFFFF` |
| App Name | blue_yourself |
| Bundle ID (iOS) | `com.blueyourself.app` |
| Bundle ID (watchOS) | `com.blueyourself.watchkitapp` |

## MVP Features

### Included

1. **Authentication**
   - Bluesky OAuth via iOS companion app
   - Token sync to Apple Watch via WatchConnectivity
   - Secure token storage in Keychain

2. **Timeline Feed**
   - Chronological following feed
   - 20 posts per page with pagination
   - Pull-to-refresh
   - Cached for offline viewing

3. **Post Display**
   - Author name and @handle
   - Post text (truncated in list, full in detail)
   - Relative timestamps
   - Engagement counts (likes, reposts, replies)

4. **Interactions**
   - Like posts (tap heart to toggle)
   - Repost posts (tap repost to toggle)
   - Optimistic UI updates

5. **Profile Cards**
   - Tap avatar to see profile card
   - Display name, handle, bio
   - Follower/following/post counts

### Excluded (Future Versions)

- Posting new content
- Replying to posts
- Notifications
- Watch complications
- Full profile browsing
- Search
- Custom/algorithmic feeds
- Direct messages

## Technical Architecture

### Platform Requirements

| Platform | Minimum Version |
|----------|-----------------|
| watchOS | 10.0 |
| iOS | 17.0 |
| Swift | 5.9 |

### Dependencies

| Dependency | Purpose |
|------------|---------|
| ATProtoKit | AT Protocol / Bluesky SDK |
| SwiftUI | UI Framework |
| WatchConnectivity | iOS ↔ watchOS communication |

### Project Structure

```
blue_yourself/
├── BlueYourself/                    # iOS companion app
│   ├── App/
│   │   └── BlueYourselfApp.swift
│   ├── Auth/
│   │   └── OAuthManager.swift
│   └── Services/
│       └── AuthSyncManager.swift
│
├── BlueYourselfTests/               # iOS tests
│   └── OAuthManagerTests.swift
│
├── BlueYourselfWatch/               # watchOS app
│   ├── App/
│   │   └── BlueYourselfWatchApp.swift
│   ├── Views/
│   │   ├── FeedView.swift
│   │   ├── PostRow.swift
│   │   ├── PostDetailView.swift
│   │   └── ProfileCardView.swift
│   ├── Services/
│   │   ├── TimelineService.swift
│   │   ├── InteractionService.swift
│   │   ├── ProfileService.swift
│   │   └── WatchSessionManager.swift
│   └── Models/
│
├── BlueYourselfWatchTests/          # watchOS tests
│   ├── TimelineServiceTests.swift
│   ├── InteractionServiceTests.swift
│   └── ProfileServiceTests.swift
│
├── Shared/                          # Shared code
│   ├── Models/
│   │   └── Post.swift
│   └── Networking/
│
├── SharedTests/                     # Shared tests
│   ├── PostModelTests.swift
│   └── AuthSyncManagerTests.swift
│
└── docs/
    └── design/
        ├── MVP.md (this file)
        ├── AUTH.md
        ├── FEED.md
        ├── INTERACTIONS.md
        ├── PROFILES.md
        └── POST_DETAIL.md
```

## Authentication Flow

```
┌─────────────────────────────────────────────────────────────┐
│                    iOS Companion App                         │
│  ┌────────────────────────────────────────────────────────┐ │
│  │ 1. User taps "Sign in with Bluesky"                    │ │
│  │ 2. ASWebAuthenticationSession opens Bluesky OAuth      │ │
│  │ 3. User approves, callback received                    │ │
│  │ 4. ATProtoKit exchanges code for tokens               │ │
│  │ 5. Tokens stored in Keychain                          │ │
│  │ 6. AuthSyncManager sends tokens to watch              │ │
│  └────────────────────────────────────────────────────────┘ │
│                          │                                   │
│                          │ WatchConnectivity                │
│                          ▼                                   │
│  ┌────────────────────────────────────────────────────────┐ │
│  │                    Apple Watch                          │ │
│  │ 7. WatchSessionManager receives tokens                 │ │
│  │ 8. Tokens stored locally                               │ │
│  │ 9. Feed becomes available                              │ │
│  └────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────┘
```

## API Endpoints Used

### Feed

```
GET /xrpc/app.bsky.feed.getTimeline
  ?limit=20
  &cursor=<pagination_cursor>

Response: {
  feed: FeedViewPost[],
  cursor: string
}
```

### Interactions

```
# Like
POST /xrpc/com.atproto.repo.createRecord
  collection: app.bsky.feed.like
  record: { subject: { uri, cid }, createdAt }

# Unlike
POST /xrpc/com.atproto.repo.deleteRecord
  collection: app.bsky.feed.like
  rkey: <like_rkey>

# Repost
POST /xrpc/com.atproto.repo.createRecord
  collection: app.bsky.feed.repost
  record: { subject: { uri, cid }, createdAt }

# Unrepost
POST /xrpc/com.atproto.repo.deleteRecord
  collection: app.bsky.feed.repost
  rkey: <repost_rkey>
```

### Profiles

```
GET /xrpc/app.bsky.actor.getProfile
  ?actor=<handle_or_did>

Response: {
  did, handle, displayName, description,
  avatar, banner, followersCount, followsCount, postsCount
}
```

## UI Specifications

### Feed View (List)

```
┌─────────────────────────────────────┐
│ ┌───┐ Display Name                  │
│ │ A │ @handle · 2h                  │
│ └───┘                               │
│ Post text truncated to two         │
│ lines maximum with ellipsis...     │
│ ♡ 12  ↻ 3  💬 5                     │
├─────────────────────────────────────┤
│ ┌───┐ Display Name                  │
│ │ A │ @handle · 5h                  │
│ └───┘                               │
│ Another post preview here          │
│ that also gets truncated...        │
│ ♡ 45  ↻ 8  💬 12                    │
└─────────────────────────────────────┘
```

### Post Detail View

```
┌─────────────────────────────────────┐
│ ┌─────┐                             │
│ │     │ Display Name                │
│ │ AVA │ @handle                     │
│ └─────┘                             │
│                                     │
│ Full post text displayed here      │
│ without any truncation. Can be     │
│ scrollable if needed for longer    │
│ posts up to 300 characters.        │
│                                     │
│ 2:30 PM · Feb 4, 2026              │
│                                     │
│ ♡ 12 likes  ↻ 3 reposts            │
│                                     │
│     [♡]        [↻]                 │
│     Like      Repost               │
└─────────────────────────────────────┘
```

### Profile Card

```
┌─────────────────────────────────────┐
│         ┌───────┐                   │
│         │       │                   │
│         │ AVATAR│                   │
│         │       │                   │
│         └───────┘                   │
│       Display Name                  │
│        @handle                      │
│                                     │
│ Bio text here, truncated to        │
│ about 3 lines maximum...           │
│                                     │
│  123        456        789          │
│ Posts    Following   Followers     │
└─────────────────────────────────────┘
```

## Development Methodology

### Test-Driven Development (TDD)

Every feature follows red-green-refactor:

1. **Documentation** - Write design doc first
2. **Red** - Write failing tests
3. **Green** - Implement to pass tests
4. **Refactor** - Clean up while tests pass

### Git Workflow

- `main` - stable, always passing
- `setup/*` - project setup branches
- `feature/*` - feature development branches

Each feature:
1. Branch from `main`
2. Develop with TDD
3. PR with tests passing
4. Merge to `main`
5. Tag release

### Decision Tracking

All decisions logged in deciduous:
- Goals, decisions, options, outcomes
- Actions linked to commits
- Graph viewable at `docs/` via GitHub Pages

## Implementation Phases

| Phase | Branch | Deliverable |
|-------|--------|-------------|
| 1 | `setup/initial-project` | Xcode project, deps, docs |
| 2 | `feature/oauth-auth` | OAuth + WatchConnectivity |
| 3 | `feature/timeline-feed` | Feed display |
| 3b | `feature/interactions` | Like/repost |
| 3c | `feature/profile-cards` | Profile cards |
| 4 | `feature/post-detail` | Detail view |
| 5 | `feature/polish` | Error handling, branding |

## Success Criteria

The MVP is complete when:

- [ ] User can sign in via iOS app
- [ ] Watch automatically receives auth
- [ ] Feed displays chronological timeline
- [ ] Can scroll and paginate
- [ ] Can pull to refresh
- [ ] Can like/unlike posts
- [ ] Can repost/unrepost posts
- [ ] Can tap avatar to see profile card
- [ ] Can tap post to see full detail
- [ ] Works offline with cached data
- [ ] All tests passing
