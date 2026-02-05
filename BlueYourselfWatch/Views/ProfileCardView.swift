import SwiftUI

/// Displays a compact profile card when tapping on a user's avatar.
struct ProfileCardView: View {
    let author: Author
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                // Avatar
                AsyncImage(url: author.avatarURL) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Circle()
                        .fill(Color.gray.opacity(0.3))
                }
                .frame(width: 60, height: 60)
                .clipShape(Circle())

                // Name and handle
                VStack(spacing: 4) {
                    Text(author.displayName ?? author.handle)
                        .font(.headline)
                        .lineLimit(1)

                    Text("@\(author.handle)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }

                // Bio
                if let description = author.description, !description.isEmpty {
                    Text(description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(3)
                        .multilineTextAlignment(.center)
                }

                // Stats
                HStack(spacing: 16) {
                    statColumn(count: author.postsCount ?? 0, label: "Posts")
                    statColumn(count: author.followsCount ?? 0, label: "Following")
                    statColumn(count: author.followersCount ?? 0, label: "Followers")
                }
                .padding(.top, 8)

                // Done button
                Button("Done") {
                    dismiss()
                }
                .padding(.top, 8)
            }
            .padding()
        }
    }

    private func statColumn(count: Int, label: String) -> some View {
        VStack(spacing: 2) {
            Text(formatCount(count))
                .font(.headline)

            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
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
    ProfileCardView(author: Post.preview.author)
}
