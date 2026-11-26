import SwiftData
import SwiftUI

/// The Saved tab: the watch later list, newest first.
struct SavedMoviesView: View {
    /// `@Query` reads the database and redraws the view whenever the saved movies change.
    @Query(sort: \SavedMovie.savedAt, order: .reverse) private var savedMovies: [SavedMovie]
    private let loadDetails: MovieDetailsLoader

    init(loadDetails: @escaping MovieDetailsLoader) {
        self.loadDetails = loadDetails
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Saved")
                .navigationDestination(for: Movie.self) { movie in movieDetail(movie) }
        }
    }

    @ViewBuilder
    private var content: some View {
        if savedMovies.isEmpty {
            ContentUnavailableView(
                "No saved movies",
                systemImage: symbolNameSaved,
                description: Text("Tap the bookmark on the details of a movie to save it here.")
            )
        } else {
            MovieGrid(title: "Watch Later", movies: moviesFromSaved(savedMovies))
        }
    }

    private func movieDetail(_ movie: Movie) -> some View {
        MovieDetailView(movie: movie, loadDetails: loadDetails)
    }
}

/// A bookmark that saves the movie, filled when the movie is saved. Tapping it again removes it.
struct SaveMovieButton: View {
    let movie: Movie
    @Environment(\.modelContext) private var modelContext

    /// Only the saved copies of this movie, so the icon follows the database by itself.
    @Query private var savedCopies: [SavedMovie]

    init(movie: Movie) {
        self.movie = movie
        let movieId = movie.id
        _savedCopies = Query(filter: #Predicate { savedMovie in savedMovie.movieId == movieId })
    }

    var body: some View {
        let isSaved = !savedCopies.isEmpty
        Button {
            toggleSavedMovie(modelContext, movie, now: .now)
        } label: {
            Label(
                isSaved ? "Remove from Saved" : "Save",
                systemImage: isSaved ? symbolNameSavedFilled : symbolNameSaved
            )
        }
    }
}

#Preview {
    SavedMoviesView(loadDetails: fetchMovieDetails)
        .modelContainer(for: storedModelTypes, inMemory: true)
}
