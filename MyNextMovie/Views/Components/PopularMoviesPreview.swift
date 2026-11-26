import SwiftUI

/// Loads popular movies from TMDB for a preview of one movie, then shows `content`.
/// Previews need the TMDB key in `Config/Secrets.xcconfig`, like the app.
///
///     #Preview {
///         PopularMoviesPreview { movies in
///             MovieCardView(movie: movies[0])
///         }
///     }
struct PopularMoviesPreview<Content: View>: View {
    private let content: ([Movie]) -> Content

    @State private var state = LoadState.idle
    @State private var movies: [Movie] = []
    @State private var errorMessage = ""

    /// Written by hand: the private fields would make the memberwise initializer private.
    init(@ViewBuilder content: @escaping ([Movie]) -> Content) {
        self.content = content
    }

    var body: some View {
        stateContent
            .task { await load() }
    }

    @ViewBuilder
    private var stateContent: some View {
        switch state {
        case .idle, .loading:
            ProgressView()
        case .loaded:
            content(movies)
        case .failed:
            Text(errorMessage)
                .foregroundStyle(.secondary)
                .padding()
        }
    }

    private func load() async {
        state = .loading
        do {
            movies = try await fetchPopularMovies()
            // `content` reads `movies[0]`, so an empty list would crash the preview.
            if movies.isEmpty {
                throw TMDBError(message: "TMDB returned no popular movies.")
            }
            state = .loaded
        } catch {
            // A static preview cancels the task before TMDB answers. Keep the spinner then.
            if isCancellation(error) {
                return
            }
            errorMessage = error.localizedDescription
            state = .failed
        }
    }
}
