import SwiftUI
#if os(watchOS)
import WatchKit
#endif

/// Displays a single post in the feed list.
/// Shows author info, truncated text, and interactive engagement buttons.
struct PostRow: View {
    @Binding var post: Post
    @State private var isLiking = false
    @State private var isReposting = false
    @State private var showingProfileCard = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Author row
            HStack(spacing: 8) {
                // Avatar (tap for profile card)
                Button(action: { showingProfileCard = true }) {
                    AsyncImage(url: post.author.avatarURL) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Circle()
                            .fill(Color.gray.opacity(0.3))
                    }
                    .frame(width: 28, height: 28)
                    .clipShape(Circle())
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 0) {
                    Text(post.author.displayName ?? post.author.handle)
                        .font(.caption)
                        .fontWeight(.semibold)
                        .lineLimit(1)

                    HStack(spacing: 4) {
                        Text("@\(post.author.handle)")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .lineLimit(1)

                        Text("·")
                            .foregroundColor(.secondary)

                        Text(post.relativeTimestamp)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()
            }

            // Post text
            Text(post.text)
                .font(.caption)
                .lineLimit(2)

            // Interactive engagement buttons
            HStack(spacing: 12) {
                // Like button
                Button(action: { Task { await toggleLike() } }) {
                    HStack(spacing: 2) {
                        Image(systemName: post.viewer?.liked == true ? "heart.fill" : "heart")
                            .foregroundColor(post.viewer?.liked == true ? .red : .secondary)
                        if post.likeCount > 0 {
                            Text(formatCount(post.likeCount))
                        }
                    }
                }
                .buttonStyle(.plain)
                .disabled(isLiking)

                // Repost button
                Button(action: { Task { await toggleRepost() } }) {
                    HStack(spacing: 2) {
                        Image(systemName: "arrow.2.squarepath")
                            .foregroundColor(post.viewer?.reposted == true ? .green : .secondary)
                        if post.repostCount > 0 {
                            Text(formatCount(post.repostCount))
                        }
                    }
                }
                .buttonStyle(.plain)
                .disabled(isReposting)

                // Reply count (not interactive for MVP)
                HStack(spacing: 2) {
                    Image(systemName: "bubble.right")
                    if post.replyCount > 0 {
                        Text(formatCount(post.replyCount))
                    }
                }
            }
            .font(.caption2)
            .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
        .sheet(isPresented: $showingProfileCard) {
            ProfileCardView(author: post.author)
        }
    }

    // MARK: - Interactions

    private func toggleLike() async {
        let wasLiked = post.viewer?.liked ?? false
        let previousLikeURI = post.viewer?.like

        // Optimistic update
        isLiking = true
        if wasLiked {
            post.viewer?.like = nil
            post.likeCount = max(0, post.likeCount - 1)
        } else {
            post.viewer?.like = "pending"
            post.likeCount += 1
        }

        do {
            if wasLiked, let likeURI = previousLikeURI {
                try await InteractionService.shared.unlikePost(likeURI: likeURI)
                post.viewer?.like = nil
            } else {
                let likeURI = try await InteractionService.shared.likePost(
                    uri: post.uri,
                    cid: post.cid
                )
                post.viewer?.like = likeURI
            }
            playSuccessHaptic()
        } catch {
            // Revert on failure
            if wasLiked {
                post.viewer?.like = previousLikeURI
                post.likeCount += 1
            } else {
                post.viewer?.like = nil
                post.likeCount = max(0, post.likeCount - 1)
            }
            playFailureHaptic()
        }

        isLiking = false
    }

    private func toggleRepost() async {
        let wasReposted = post.viewer?.reposted ?? false
        let previousRepostURI = post.viewer?.repost

        // Optimistic update
        isReposting = true
        if wasReposted {
            post.viewer?.repost = nil
            post.repostCount = max(0, post.repostCount - 1)
        } else {
            post.viewer?.repost = "pending"
            post.repostCount += 1
        }

        do {
            if wasReposted, let repostURI = previousRepostURI {
                try await InteractionService.shared.unrepostPost(repostURI: repostURI)
                post.viewer?.repost = nil
            } else {
                let repostURI = try await InteractionService.shared.repostPost(
                    uri: post.uri,
                    cid: post.cid
                )
                post.viewer?.repost = repostURI
            }
            playSuccessHaptic()
        } catch {
            // Revert on failure
            if wasReposted {
                post.viewer?.repost = previousRepostURI
                post.repostCount += 1
            } else {
                post.viewer?.repost = nil
                post.repostCount = max(0, post.repostCount - 1)
            }
            playFailureHaptic()
        }

        isReposting = false
    }

    // MARK: - Helpers

    private func formatCount(_ count: Int) -> String {
        if count >= 1_000_000 {
            return String(format: "%.1fM", Double(count) / 1_000_000)
        } else if count >= 1_000 {
            return String(format: "%.1fK", Double(count) / 1_000)
        }
        return "\(count)"
    }

    private func playSuccessHaptic() {
        #if os(watchOS)
        WKInterfaceDevice.current().play(.success)
        #endif
    }

    private func playFailureHaptic() {
        #if os(watchOS)
        WKInterfaceDevice.current().play(.failure)
        #endif
    }
}

// MARK: - Read-only variant for non-interactive contexts

struct PostRowReadOnly: View {
    let post: Post

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Author row
            HStack(spacing: 8) {
                AsyncImage(url: post.author.avatarURL) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Circle()
                        .fill(Color.gray.opacity(0.3))
                }
                .frame(width: 28, height: 28)
                .clipShape(Circle())

                VStack(alignment: .leading, spacing: 0) {
                    Text(post.author.displayName ?? post.author.handle)
                        .font(.caption)
                        .fontWeight(.semibold)
                        .lineLimit(1)

                    HStack(spacing: 4) {
                        Text("@\(post.author.handle)")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .lineLimit(1)

                        Text("·")
                            .foregroundColor(.secondary)

                        Text(post.relativeTimestamp)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()
            }

            Text(post.text)
                .font(.caption)
                .lineLimit(2)

            HStack(spacing: 12) {
                HStack(spacing: 2) {
                    Image(systemName: post.viewer?.liked == true ? "heart.fill" : "heart")
                        .foregroundColor(post.viewer?.liked == true ? .red : .secondary)
                    if post.likeCount > 0 {
                        Text(formatCount(post.likeCount))
                    }
                }

                HStack(spacing: 2) {
                    Image(systemName: "arrow.2.squarepath")
                        .foregroundColor(post.viewer?.reposted == true ? .green : .secondary)
                    if post.repostCount > 0 {
                        Text(formatCount(post.repostCount))
                    }
                }

                HStack(spacing: 2) {
                    Image(systemName: "bubble.right")
                    if post.replyCount > 0 {
                        Text(formatCount(post.replyCount))
                    }
                }
            }
            .font(.caption2)
            .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }

    private func formatCount(_ count: Int) -> String {
        if count >= 1_000_000 {
            return String(format: "%.1fM", Double(count) / 1_000_000)
        } else if count >= 1_000 {
            return String(format: "%.1fK", Double(count) / 1_000)
        }
        return "\(count)"
    }
}

#Preview {
    PostRowReadOnly(post: .preview)
}
