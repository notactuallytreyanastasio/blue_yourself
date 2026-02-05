import SwiftUI

/// Displays a single post in the feed list.
/// Shows author info, truncated text, and engagement counts.
struct PostRow: View {
    let post: Post

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Author row
            HStack(spacing: 8) {
                // Avatar (tap for profile card)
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

            // Post text
            Text(post.text)
                .font(.caption)
                .lineLimit(2)

            // Engagement counts
            HStack(spacing: 12) {
                engagementCount(icon: "heart", count: post.likeCount, filled: post.viewer?.liked == true)
                engagementCount(icon: "arrow.2.squarepath", count: post.repostCount, filled: post.viewer?.reposted == true)
                engagementCount(icon: "bubble.right", count: post.replyCount)
            }
            .font(.caption2)
            .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func engagementCount(icon: String, count: Int, filled: Bool = false) -> some View {
        HStack(spacing: 2) {
            Image(systemName: filled ? "\(icon).fill" : icon)
                .foregroundColor(filled ? .red : .secondary)
            if count > 0 {
                Text(formatCount(count))
            }
        }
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
    PostRow(post: .preview)
}
