import Foundation
import SwiftData

// Reading and writing the database. Every function gets the `context` and the current date
// `now` as parameters: the app passes its context and `Date.now`, the tests an in-memory
// database and a fixed date.

// MARK: - Watch later list

/// The saved copies of the movie: an empty array or one copy, `movieId` is unique.
func fetchSavedMovies(_ context: ModelContext, movieId: Int) -> [SavedMovie] {
    let descriptor = FetchDescriptor<SavedMovie>(
        predicate: #Predicate { savedMovie in savedMovie.movieId == movieId }
    )
    return (try? context.fetch(descriptor)) ?? []
}

func isMovieSaved(_ context: ModelContext, movieId: Int) -> Bool {
    return !fetchSavedMovies(context, movieId: movieId).isEmpty
}

/// Saves the movie, or removes it when it is already saved.
func toggleSavedMovie(_ context: ModelContext, _ movie: Movie, now: Date) {
    let savedCopies = fetchSavedMovies(context, movieId: movie.id)
    if savedCopies.isEmpty {
        context.insert(SavedMovie(movie: movie, savedAt: now))
        return
    }
    for savedCopy in savedCopies {
        context.delete(savedCopy)
    }
}

/// Views and navigation work with `Movie`, so the saved copy goes back to one.
func movieFromSaved(_ savedMovie: SavedMovie) -> Movie {
    return Movie(
        id: savedMovie.movieId,
        title: savedMovie.title,
        overview: savedMovie.overview,
        releaseDate: savedMovie.releaseDate,
        posterPath: savedMovie.posterPath,
        voteAverage: savedMovie.voteAverage,
        genreIds: savedMovie.genreIds
    )
}

func moviesFromSaved(_ savedMovies: [SavedMovie]) -> [Movie] {
    var movies: [Movie] = []
    for savedMovie in savedMovies {
        movies.append(movieFromSaved(savedMovie))
    }
    return movies
}

// MARK: - Search history

let maxSearchHistoryCount = 10

/// Remembers the search. A text already in the history gets the new date and moves to the top.
func recordSearch(_ context: ModelContext, query: String, now: Date) {
    let trimmedQuery = query.trimmingCharacters(in: .whitespaces)
    if trimmedQuery.isEmpty {
        return
    }
    let descriptor = FetchDescriptor<SearchHistoryEntry>(
        predicate: #Predicate { entry in entry.query == trimmedQuery }
    )
    let existingEntries = (try? context.fetch(descriptor)) ?? []
    if let existingEntry = existingEntries.first {
        // Assigning to the field is enough, SwiftData saves the change by itself.
        existingEntry.searchedAt = now
    } else {
        context.insert(SearchHistoryEntry(query: trimmedQuery, searchedAt: now))
    }
    removeOldSearches(context)
}

/// Newest first, at most `maxSearchHistoryCount`.
func recentSearches(_ context: ModelContext) -> [SearchHistoryEntry] {
    let newestFirst = fetchSearchesNewestFirst(context)
    return Array(newestFirst.prefix(maxSearchHistoryCount))
}

func clearSearchHistory(_ context: ModelContext) {
    // `context.delete(model:)` skips entries not yet written to disk, so delete them one by one.
    let entries = (try? context.fetch(FetchDescriptor<SearchHistoryEntry>())) ?? []
    for entry in entries {
        context.delete(entry)
    }
}

/// Keeps the `maxSearchHistoryCount` newest entries and deletes the older ones.
/// `fetchOffset` skips entries not yet written to disk, so the whole list is counted here.
private func removeOldSearches(_ context: ModelContext) {
    let newestFirst = fetchSearchesNewestFirst(context)
    for entry in newestFirst.dropFirst(maxSearchHistoryCount) {
        context.delete(entry)
    }
}

private func fetchSearchesNewestFirst(_ context: ModelContext) -> [SearchHistoryEntry] {
    let descriptor = FetchDescriptor<SearchHistoryEntry>(
        sortBy: [SortDescriptor(\.searchedAt, order: .reverse)]
    )
    return (try? context.fetch(descriptor)) ?? []
}

// MARK: - Response cache

/// Keeps the JSON under the key. One key holds one answer, a new one replaces the old one.
func storeCachedResponse(_ context: ModelContext, key: String, data: Data, now: Date) {
    if let cachedResponse = fetchCachedResponses(context, key: key).first {
        cachedResponse.data = data
        cachedResponse.fetchedAt = now
        return
    }
    context.insert(CachedResponse(key: key, data: data, fetchedAt: now))
}

/// The JSON kept under the key, empty `Data()` when there is none.
func cachedResponseData(_ context: ModelContext, key: String) -> Data {
    return fetchCachedResponses(context, key: key).first?.data ?? Data()
}

/// Tries `fetch` first and keeps its answer. When `fetch` fails, returns the kept answer,
/// and when there is none either, throws the error of `fetch` on.
func fetchWithCacheFallback(
    _ context: ModelContext,
    key: String,
    fetch: () async throws -> Data
) async throws -> Data {
    do {
        let freshData = try await fetch()
        storeCachedResponse(context, key: key, data: freshData, now: .now)
        return freshData
    } catch {
        let cachedData = cachedResponseData(context, key: key)
        if cachedData.isEmpty {
            throw error
        }
        return cachedData
    }
}

private func fetchCachedResponses(_ context: ModelContext, key: String) -> [CachedResponse] {
    let descriptor = FetchDescriptor<CachedResponse>(
        predicate: #Predicate { cachedResponse in cachedResponse.key == key }
    )
    return (try? context.fetch(descriptor)) ?? []
}
