import SwiftUI

/// Main feed view displaying the user's chronological following timeline.
struct FeedView: View {
    @StateObject private var viewModel = FeedViewModel()
    @State private var showingSettings = false

    var body: some View {
        NavigationStack {
            Group {
                switch viewModel.state {
                case .loading:
                    loadingSkeleton

                case .loaded:
                    if viewModel.posts.isEmpty {
                        emptyState
                    } else {
                        feedList
                    }

                case .error(let error):
                    errorState(error: error)
                }
            }
            .navigationTitle("Feed")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { showingSettings = true }) {
                        Image(systemName: "gearshape")
                            .font(.system(size: 12))
                    }
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
        }
        .task {
            await viewModel.loadFeed()
        }
    }

    // MARK: - Subviews

    private var feedList: some View {
        List {
            ForEach($viewModel.posts) { $post in
                NavigationLink(value: post) {
                    PostRow(post: $post)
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

    private var loadingSkeleton: some View {
        List {
            SkeletonPostRow()
        }
        .listStyle(.carousel)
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

    private func errorState(error: FeedViewModel.FeedError) -> some View {
        VStack(spacing: 12) {
            Image(systemName: error.icon)
                .font(.largeTitle)
                .foregroundColor(.orange)

            Text(error.errorDescription ?? "Error")
                .font(.headline)
                .multilineTextAlignment(.center)

            if viewModel.retryCount > 0 {
                Text("Retried \(viewModel.retryCount)x")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            if error.canRetry {
                Button("Try Again") {
                    Task {
                        await viewModel.loadFeed()
                    }
                }
            }
        }
        .padding()
    }
}

// MARK: - View Model

@MainActor
final class FeedViewModel: ObservableObject {
    enum State: Equatable {
        case loading
        case loaded
        case error(FeedError)
    }

    enum FeedError: Equatable, LocalizedError {
        case notAuthenticated
        case network
        case serverError(Int)
        case unknown(String)

        var errorDescription: String? {
            switch self {
            case .notAuthenticated:
                return "Sign in on iPhone"
            case .network:
                return "No connection"
            case .serverError(let code):
                return "Server error (\(code))"
            case .unknown(let message):
                return message
            }
        }

        var icon: String {
            switch self {
            case .notAuthenticated:
                return "iphone.and.arrow.forward"
            case .network:
                return "wifi.slash"
            case .serverError:
                return "exclamationmark.icloud"
            case .unknown:
                return "exclamationmark.triangle"
            }
        }

        var canRetry: Bool {
            switch self {
            case .notAuthenticated:
                return false
            default:
                return true
            }
        }
    }

    @Published private(set) var state: State = .loading
    @Published var posts: [Post] = []
    @Published private(set) var hasMore = true
    @Published private(set) var retryCount = 0

    private var cursor: String?
    private let maxRetries = 3

    func loadFeed() async {
        state = .loading
        retryCount = 0
        await performLoad()
    }

    private func performLoad() async {
        do {
            let result = try await TimelineService.shared.getTimeline(cursor: nil)
            posts = result.posts
            cursor = result.cursor
            hasMore = result.cursor != nil
            state = .loaded
            retryCount = 0
        } catch let error as TimelineError {
            let feedError = mapError(error)
            if feedError.canRetry && retryCount < maxRetries {
                retryCount += 1
                // Exponential backoff: 1s, 2s, 4s
                let delay = UInt64(pow(2.0, Double(retryCount - 1))) * 1_000_000_000
                try? await Task.sleep(nanoseconds: delay)
                await performLoad()
            } else {
                state = .error(feedError)
            }
        } catch {
            state = .error(.unknown(error.localizedDescription))
        }
    }

    private func mapError(_ error: TimelineError) -> FeedError {
        switch error {
        case .notAuthenticated, .unauthorized:
            return .notAuthenticated
        case .invalidURL, .invalidResponse:
            return .network
        case .rateLimited:
            return .serverError(429)
        case .serverError(let code):
            return .serverError(code)
        }
    }

    func loadMore() async {
        guard hasMore, let cursor = cursor else { return }

        do {
            let result = try await TimelineService.shared.getTimeline(cursor: cursor)
            posts.append(contentsOf: result.posts)
            self.cursor = result.cursor
            hasMore = result.cursor != nil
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
            state = .loaded
        } catch {
            // Keep existing posts on refresh failure
        }
    }
}

// MARK: - Skeleton Loading

struct SkeletonPostRow: View {
    @State private var isAnimating = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Author row skeleton
            HStack(spacing: 6) {
                Circle()
                    .fill(Color.gray.opacity(0.3))
                    .frame(width: 24, height: 24)

                VStack(alignment: .leading, spacing: 2) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 70, height: 9)

                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.gray.opacity(0.2))
                        .frame(width: 50, height: 7)
                }

                Spacer()
            }

            // Text skeleton - more lines for full post display
            VStack(alignment: .leading, spacing: 4) {
                ForEach(0..<4, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.gray.opacity(0.25 - Double(i) * 0.03))
                        .frame(height: 9)
                        .frame(maxWidth: i == 3 ? 100 : .infinity)
                }
            }

            Spacer(minLength: 4)

            // Engagement skeleton
            HStack(spacing: 16) {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.gray.opacity(0.15))
                        .frame(width: 20, height: 8)
                }
                Spacer()
            }
        }
        .opacity(isAnimating ? 0.6 : 1.0)
        .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: isAnimating)
        .onAppear { isAnimating = true }
    }
}

#Preview("Feed") {
    FeedView()
}

#Preview("Skeleton") {
    List {
        SkeletonPostRow()
        SkeletonPostRow()
        SkeletonPostRow()
    }
    .listStyle(.carousel)
}
