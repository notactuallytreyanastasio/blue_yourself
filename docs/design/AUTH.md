# Authentication Design Document

## Overview

blue_yourself uses Bluesky's OAuth 2.0 authentication with the AT Protocol. Due to watchOS limitations, authentication is handled on the iOS companion app and synced to the watch via WatchConnectivity.

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                         iOS App                                  │
│  ┌─────────────────────────────────────────────────────────────┐│
│  │                     OAuthManager                             ││
│  │  - Initiates OAuth flow via ASWebAuthenticationSession      ││
│  │  - Handles PKCE code verifier/challenge                     ││
│  │  - Exchanges auth code for tokens                           ││
│  │  - Stores tokens in Keychain                                ││
│  │  - Manages token refresh                                    ││
│  └─────────────────────────────────────────────────────────────┘│
│                              │                                   │
│                              ▼                                   │
│  ┌─────────────────────────────────────────────────────────────┐│
│  │                   AuthSyncManager                            ││
│  │  - Syncs auth state to watch via WatchConnectivity          ││
│  │  - Uses transferUserInfo (guaranteed delivery)              ││
│  │  - Also uses sendMessage (immediate when reachable)         ││
│  └─────────────────────────────────────────────────────────────┘│
└─────────────────────────────────────────────────────────────────┘
                              │
                              │ WatchConnectivity
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│                       watchOS App                                │
│  ┌─────────────────────────────────────────────────────────────┐│
│  │                  WatchSessionManager                         ││
│  │  - Receives auth tokens from iOS                            ││
│  │  - Stores tokens in UserDefaults                            ││
│  │  - Provides tokens for API requests                         ││
│  └─────────────────────────────────────────────────────────────┘│
└─────────────────────────────────────────────────────────────────┘
```

## OAuth 2.0 Flow (AT Protocol)

### 1. Discovery

```
GET /.well-known/oauth-authorization-server
Host: bsky.social
```

Returns:
- `authorization_endpoint`: Where to send user for auth
- `token_endpoint`: Where to exchange code for tokens
- `pushed_authorization_request_endpoint`: PAR endpoint

### 2. Pushed Authorization Request (PAR)

AT Protocol requires PAR - we push auth params to server first:

```
POST /oauth/par
Content-Type: application/x-www-form-urlencoded

client_id=https://blue-yourself.app/client-metadata.json
redirect_uri=blueyourself://oauth/callback
response_type=code
scope=atproto
code_challenge=<PKCE_CHALLENGE>
code_challenge_method=S256
state=<RANDOM_STATE>
```

Response:
```json
{
  "request_uri": "urn:ietf:params:oauth:request_uri:...",
  "expires_in": 60
}
```

### 3. User Authorization

Redirect user to:
```
GET /oauth/authorize?client_id=...&request_uri=<from_PAR>
```

User signs in and approves. Redirects back to:
```
blueyourself://oauth/callback?code=<AUTH_CODE>&state=<STATE>&iss=<ISSUER>
```

### 4. Token Exchange

```
POST /oauth/token
Content-Type: application/x-www-form-urlencoded

grant_type=authorization_code
code=<AUTH_CODE>
redirect_uri=blueyourself://oauth/callback
client_id=https://blue-yourself.app/client-metadata.json
code_verifier=<PKCE_VERIFIER>
```

Response:
```json
{
  "access_token": "...",
  "token_type": "DPoP",
  "expires_in": 3600,
  "refresh_token": "...",
  "scope": "atproto",
  "sub": "did:plc:..."
}
```

### 5. DPoP (Demonstrating Proof-of-Possession)

AT Protocol requires DPoP headers on all authenticated requests:

```
DPoP: <JWT signed with ephemeral key>
Authorization: DPoP <access_token>
```

DPoP JWT payload:
```json
{
  "jti": "<unique_id>",
  "htm": "GET",
  "htu": "https://bsky.social/xrpc/...",
  "iat": 1234567890,
  "ath": "<hash_of_access_token>"
}
```

## ATProtoKit Integration

ATProtoKit handles most of the OAuth complexity:

```swift
import ATProtoKit

// Create configuration
let config = ATProtocolConfiguration(handle: "user.bsky.social")

// Authenticate (handles PAR, PKCE, DPoP internally)
try await config.authenticate(using: .webAuthentication(
    presentationContextProvider: self
))

// Access tokens
let session = config.session
let accessToken = session?.accessToken
let refreshToken = session?.refreshToken
let did = session?.did
```

## Token Storage

### iOS (Keychain)

```swift
struct KeychainKeys {
    static let accessToken = "com.blueyourself.accessToken"
    static let refreshToken = "com.blueyourself.refreshToken"
    static let userDID = "com.blueyourself.userDID"
    static let dpopKey = "com.blueyourself.dpopKey"
}

// Store
KeychainHelper.save(accessToken, forKey: KeychainKeys.accessToken)

// Retrieve
let token = KeychainHelper.load(KeychainKeys.accessToken)

// Delete
KeychainHelper.delete(KeychainKeys.accessToken)
```

### watchOS (UserDefaults + Keychain)

For watch, we use UserDefaults for quick access but could migrate to Keychain:

```swift
// Store
UserDefaults.standard.set(accessToken, forKey: "accessToken")

// Retrieve
let token = UserDefaults.standard.string(forKey: "accessToken")
```

## WatchConnectivity Sync Protocol

### Message Types

```swift
enum AuthMessage {
    case auth(accessToken: String, refreshToken: String, userDID: String)
    case signout
    case tokenRefresh(accessToken: String)
}
```

### iOS → Watch: Auth Sync

```swift
// After successful OAuth
func syncAuthToWatch(accessToken: String, refreshToken: String, userDID: String) {
    let message: [String: Any] = [
        "type": "auth",
        "accessToken": accessToken,
        "refreshToken": refreshToken,
        "userDID": userDID,
        "timestamp": Date().timeIntervalSince1970
    ]

    // Guaranteed delivery (even if watch not reachable now)
    session.transferUserInfo(message)

    // Immediate delivery if reachable
    if session.isReachable {
        session.sendMessage(message, replyHandler: nil, errorHandler: nil)
    }
}
```

### iOS → Watch: Sign Out

```swift
func clearAuth() {
    let message: [String: Any] = ["type": "signout"]
    session.transferUserInfo(message)
}
```

### iOS → Watch: Token Refresh

```swift
func syncRefreshedToken(accessToken: String) {
    let message: [String: Any] = [
        "type": "tokenRefresh",
        "accessToken": accessToken,
        "timestamp": Date().timeIntervalSince1970
    ]
    session.transferUserInfo(message)
}
```

## Token Refresh Flow

```
┌──────────────────────────────────────────────────────────────┐
│                    Token Refresh Flow                         │
├──────────────────────────────────────────────────────────────┤
│ 1. API request fails with 401 Unauthorized                   │
│ 2. Check if refresh token exists                             │
│ 3. Call token endpoint with refresh_token grant              │
│ 4. Receive new access_token (and possibly new refresh_token) │
│ 5. Store new tokens in Keychain                              │
│ 6. Sync new access_token to watch                            │
│ 7. Retry original request                                    │
└──────────────────────────────────────────────────────────────┘
```

```swift
func refreshToken() async throws {
    guard let refreshToken = KeychainHelper.load(.refreshToken) else {
        throw AuthError.noRefreshToken
    }

    // ATProtoKit handles this internally
    try await config.refreshSession()

    // Sync to watch
    if let newAccessToken = config.session?.accessToken {
        authSyncManager.syncRefreshedToken(accessToken: newAccessToken)
    }
}
```

## Client Metadata

For OAuth, we need to host client metadata at a public URL:

```json
// https://blue-yourself.app/client-metadata.json
{
  "client_id": "https://blue-yourself.app/client-metadata.json",
  "client_name": "blue_yourself",
  "client_uri": "https://blue-yourself.app",
  "logo_uri": "https://blue-yourself.app/logo.png",
  "redirect_uris": ["blueyourself://oauth/callback"],
  "scope": "atproto",
  "grant_types": ["authorization_code", "refresh_token"],
  "response_types": ["code"],
  "token_endpoint_auth_method": "none",
  "application_type": "native",
  "dpop_bound_access_tokens": true
}
```

For development, ATProtoKit can use a local/placeholder client_id.

## Error Handling

| Error | Cause | Recovery |
|-------|-------|----------|
| `userCancelled` | User dismissed auth | Show sign-in again |
| `invalidResponse` | Malformed server response | Show error, retry |
| `tokenExchangeFailed` | Code exchange failed | Show error, retry |
| `tokenExpired` | Access token expired | Auto-refresh |
| `refreshFailed` | Refresh token invalid | Sign out, re-auth |
| `networkError` | No connectivity | Show offline state |

## Security Considerations

1. **Never store tokens in plain text** - Use Keychain on iOS
2. **PKCE is mandatory** - Prevents auth code interception
3. **DPoP binds tokens to device** - Stolen tokens can't be used elsewhere
4. **Validate `iss` on callback** - Prevents authorization server mix-up
5. **Validate `sub` matches expected DID** - Ensures correct account
6. **Clear tokens on sign out** - Remove from Keychain and watch

## Testing Strategy

### Unit Tests

1. **OAuthManager State Tests**
   - Initial state is unauthenticated
   - Sign out clears all state
   - Sign in updates authentication state

2. **Token Storage Tests**
   - Tokens saved to Keychain correctly
   - Tokens loaded from Keychain correctly
   - Tokens cleared on sign out

3. **AuthSyncManager Tests**
   - Auth message formatted correctly
   - Sign out message sent
   - Token refresh message sent

### Integration Tests

1. **OAuth Flow** (requires network)
   - Full sign-in flow works
   - Callback URL parsed correctly
   - Tokens received and stored

2. **WatchConnectivity** (requires paired watch)
   - Auth syncs to watch
   - Watch receives and stores tokens
   - Sign out clears watch tokens

## Implementation Checklist

- [ ] Create KeychainHelper for secure storage
- [ ] Implement OAuthManager.signIn() with ATProtoKit
- [ ] Handle OAuth callback URL
- [ ] Store tokens in Keychain after auth
- [ ] Implement token refresh logic
- [ ] Sync auth to watch via AuthSyncManager
- [ ] Handle sign out (clear all tokens)
- [ ] Add error handling for all failure cases
- [ ] Write comprehensive tests
