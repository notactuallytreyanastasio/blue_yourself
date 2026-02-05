import SwiftUI

/// Displays the full content of a post with engagement options.
struct PostDetailView: View {
    let post: Post
    @State private var showingProfileCard = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // Author header
                Button(action: { showingProfileCard = true }) {
                    authorHeader
                }
                .buttonStyle(.plain)

                // Full post text
                Text(post.text)
                    .font(.body)

                // Embedded content
                if let embed = post.embed {
                    embedView(embed)
                }

                // Timestamp
                Text(formattedTimestamp)
                    .font(.caption)
                    .foregroundColor(.secondary)

                Divider()

                // Engagement stats
                engagementStats

                // Action buttons
                actionButtons
            }
            .padding()
        }
        .navigationTitle("Post")
        .sheet(isPresented: $showingProfileCard) {
            ProfileCardView(author: post.author)
        }
    }

    // MARK: - Subviews

    private var authorHeader: some View {
        HStack(spacing: 10) {
            AsyncImage(url: post.author.avatarURL) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } placeholder: {
                Circle()
                    .fill(Color.gray.opacity(0.3))
            }
            .frame(width: 40, height: 40)
            .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(post.author.displayName ?? post.author.handle)
                    .font(.headline)
                    .lineLimit(1)

                Text("@\(post.author.handle)")
                    .font(.caption)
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
                .cornerRadius(8)
                .frame(maxHeight: 120)

                if images.count > 1 {
                    Text("+\(images.count - 1) more")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

        case .external(let external):
            VStack(alignment: .leading, spacing: 4) {
                if let thumb = external.thumbURL {
                    AsyncImage(url: thumb) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Rectangle()
                            .fill(Color.gray.opacity(0.3))
                    }
                    .frame(height: 60)
                    .cornerRadius(6)
                }

                Text(external.title)
                    .font(.caption)
                    .fontWeight(.medium)
                    .lineLimit(2)
            }
            .padding(8)
            .background(Color.gray.opacity(0.1))
            .cornerRadius(8)

        case .record(let record):
            if let value = record.value, let text = value.text {
                VStack(alignment: .leading, spacing: 4) {
                    if let author = record.author {
                        Text("@\(author.handle)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Text(text)
                        .font(.caption)
                        .lineLimit(3)
                }
                .padding(8)
                .background(Color.gray.opacity(0.1))
                .cornerRadius(8)
            }

        default:
            EmptyView()
        }
    }

    private var engagementStats: some View {
        HStack(spacing: 16) {
            statItem(count: post.likeCount, label: "likes")
            statItem(count: post.repostCount, label: "reposts")
            statItem(count: post.replyCount, label: "replies")
        }
        .font(.caption)
    }

    private func statItem(count: Int, label: String) -> some View {
        HStack(spacing: 4) {
            Text("\(count)")
                .fontWeight(.semibold)
            Text(label)
                .foregroundColor(.secondary)
        }
    }

    private var actionButtons: some View {
        HStack(spacing: 20) {
            Spacer()

            Button(action: toggleLike) {
                VStack(spacing: 4) {
                    Image(systemName: post.viewer?.liked == true ? "heart.fill" : "heart")
                        .font(.title3)
                        .foregroundColor(post.viewer?.liked == true ? .red : .primary)
                    Text("Like")
                        .font(.caption2)
                }
            }
            .buttonStyle(.plain)

            Button(action: toggleRepost) {
                VStack(spacing: 4) {
                    Image(systemName: "arrow.2.squarepath")
                        .font(.title3)
                        .foregroundColor(post.viewer?.reposted == true ? .green : .primary)
                    Text("Repost")
                        .font(.caption2)
                }
            }
            .buttonStyle(.plain)

            Spacer()
        }
        .padding(.top, 8)
    }

    // MARK: - Helpers

    private var formattedTimestamp: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a · MMM d, yyyy"
        return formatter.string(from: post.indexedAt)
    }

    // MARK: - Actions

    private func toggleLike() {
        Task {
            // TODO: Implement like/unlike via InteractionService
        }
    }

    private func toggleRepost() {
        Task {
            // TODO: Implement repost/unrepost via InteractionService
        }
    }
}

#Preview {
    NavigationStack {
        PostDetailView(post: .preview)
    }
}
