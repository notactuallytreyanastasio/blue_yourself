import SwiftUI
#if os(watchOS)
import WatchKit
#endif

/// Displays the full content of a post with engagement options.
struct PostDetailView: View {
    @State private var post: Post
    @State private var showingProfileCard = false
    @State private var isLiking = false
    @State private var isReposting = false

    init(post: Post) {
        self._post = State(initialValue: post)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                // Author header
                Button(action: { showingProfileCard = true }) {
                    authorHeader
                }
                .buttonStyle(.plain)

                // Full post text
                Text(post.text)
                    .font(.system(size: 12))

                // Embedded content
                if let embed = post.embed {
                    embedView(embed)
                }

                // Timestamp
                Text(formattedTimestamp)
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)

                Divider()

                // Engagement stats
                engagementStats

                // Action buttons
                actionButtons
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
        }
        .navigationTitle("Post")
        .sheet(isPresented: $showingProfileCard) {
            ProfileCardView(author: post.author)
        }
    }

    // MARK: - Subviews

    private var authorHeader: some View {
        HStack(spacing: 6) {
            AsyncImage(url: post.author.avatarURL) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } placeholder: {
                Circle()
                    .fill(Color.gray.opacity(0.3))
            }
            .frame(width: 24, height: 24)
            .clipShape(Circle())

            VStack(alignment: .leading, spacing: 0) {
                Text(post.author.displayName ?? post.author.handle)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)

                Text("@\(post.author.handle)")
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Spacer()
        }
    }

    @ViewBuilder
    private func embedView(_ embed: Embed) -> some View {
        switch embed {
        case .images(let images):
            if let first = images.first {
                AsyncImage(url: first.thumbURL) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } placeholder: {
                    Rectangle()
                        .fill(Color.gray.opacity(0.3))
                }
                .cornerRadius(6)
                .frame(maxHeight: 80)

                if images.count > 1 {
                    Text("+\(images.count - 1) more")
                        .font(.system(size: 9))
                        .foregroundColor(.secondary)
                }
            }

        case .external(let external):
            VStack(alignment: .leading, spacing: 2) {
                if let thumb = external.thumbURL {
                    AsyncImage(url: thumb) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Rectangle()
                            .fill(Color.gray.opacity(0.3))
                    }
                    .frame(height: 40)
                    .cornerRadius(4)
                }

                Text(external.title)
                    .font(.system(size: 10, weight: .medium))
                    .lineLimit(2)
            }
            .padding(6)
            .background(Color.gray.opacity(0.1))
            .cornerRadius(6)

        case .record(let record):
            if let value = record.value, let text = value.text {
                VStack(alignment: .leading, spacing: 2) {
                    if let author = record.author {
                        Text("@\(author.handle)")
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                    }
                    Text(text)
                        .font(.system(size: 10))
                        .lineLimit(3)
                }
                .padding(6)
                .background(Color.gray.opacity(0.1))
                .cornerRadius(6)
            }

        default:
            EmptyView()
        }
    }

    private var engagementStats: some View {
        HStack(spacing: 12) {
            statItem(count: post.likeCount, label: "likes")
            statItem(count: post.repostCount, label: "reposts")
            statItem(count: post.replyCount, label: "replies")
        }
        .font(.system(size: 10))
    }

    private func statItem(count: Int, label: String) -> some View {
        HStack(spacing: 2) {
            Text("\(count)")
                .fontWeight(.semibold)
            Text(label)
                .foregroundColor(.secondary)
        }
    }

    private var actionButtons: some View {
        HStack(spacing: 24) {
            Spacer()

            Button(action: toggleLike) {
                VStack(spacing: 2) {
                    Image(systemName: post.viewer?.liked == true ? "heart.fill" : "heart")
                        .font(.system(size: 16))
                        .foregroundColor(post.viewer?.liked == true ? .red : .primary)
                    Text("Like")
                        .font(.system(size: 9))
                }
            }
            .buttonStyle(.plain)
            .disabled(isLiking)

            Button(action: toggleRepost) {
                VStack(spacing: 2) {
                    Image(systemName: "arrow.2.squarepath")
                        .font(.system(size: 16))
                        .foregroundColor(post.viewer?.reposted == true ? .green : .primary)
                    Text("Repost")
                        .font(.system(size: 9))
                }
            }
            .buttonStyle(.plain)
            .disabled(isReposting)

            Spacer()
        }
        .padding(.top, 4)
    }

    // MARK: - Helpers

    private var formattedTimestamp: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a · MMM d, yyyy"
        return formatter.string(from: post.indexedAt)
    }

    // MARK: - Actions

    private func toggleLike() {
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

        Task {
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
    }

    private func toggleRepost() {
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

        Task {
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
    }

    // MARK: - Haptics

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

#Preview {
    NavigationStack {
        PostDetailView(post: .preview)
    }
}
