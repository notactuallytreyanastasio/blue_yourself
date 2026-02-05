import SwiftUI

/// Main feed view displaying the user's chronological following timeline.
struct FeedView: View {
    @StateObject private var viewModel = FeedViewModel()

    var body: some View {
        NavigationStack {
            Group {
                switch viewModel.state {
                case .loading:
                    ProgressView("Loading...")

                case .loaded(let posts):
                    if posts.isEmpty {
                        emptyState
                    } else {
                        feedList(posts: posts)
                    }

                case .error(let message):
                    errorState(message: message)
                }
            }
            .navigationTitle("Feed")
        }
        .task {
            await viewModel.loadFeed()
        }
    }

    // MARK: - Subviews

    private func feedList(posts: [Post]) -> some View {
        List {
            ForEach(posts) { post in
                NavigationLink(value: post) {
                    PostRow(post: post)
                }
            }

            if viewModel.hasMore {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .task {
                        await viewModel.loadMore()
                    }
            }
        }
        .listStyle(.carousel)
        .refreshable {
            await viewModel.refresh()
        }
        .navigationDestination(for: Post.self) { post in
            PostDetailView(post: post)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "text.bubble")
                .font(.largeTitle)
                .foregroundColor(.secondary)

            Text("No posts yet")
                .font(.headline)

            Text("Follow some accounts to see their posts here.")
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
        }
        .padding()
    }

    private func errorState(message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundColor(.orange)

            Text("Something went wrong")
                .font(.headline)

            Text(message)
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)

            Button("Try Again") {
                Task {
                    await viewModel.loadFeed()
                }
            }
        }
        .padding()
    }
}

// MARK: - View Model

@MainActor
final class FeedViewModel: ObservableObject {
    enum State {
        case loading
        case loaded([Post])
        case error(String)
    }

    @Published private(set) var state: State = .loading
    @Published private(set) var hasMore = true

    private var cursor: String?
    private var posts: [Post] = []

    func loadFeed() async {
        state = .loading
        do {
            let result = try await TimelineService.shared.getTimeline(cursor: nil)
            posts = result.posts
            cursor = result.cursor
            hasMore = result.cursor != nil
            state = .loaded(posts)
        } catch {
            state = .error(error.localizedDescription)
        }
    }

    func loadMore() async {
        guard hasMore, let cursor = cursor else { return }

        do {
            let result = try await TimelineService.shared.getTimeline(cursor: cursor)
            posts.append(contentsOf: result.posts)
            self.cursor = result.cursor
            hasMore = result.cursor != nil
            state = .loaded(posts)
        } catch {
            // Don't change state on pagination error, just stop loading more
            hasMore = false
        }
    }

    func refresh() async {
        do {
            let result = try await TimelineService.shared.getTimeline(cursor: nil)
            posts = result.posts
            cursor = result.cursor
            hasMore = result.cursor != nil
            state = .loaded(posts)
        } catch {
            // Keep existing posts on refresh failure
        }
    }
}

#Preview {
    FeedView()
}
