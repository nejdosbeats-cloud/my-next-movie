import Foundation
import SwiftData
import Testing

@testable import MyNextMovie

/// A fixed "now", so the tests know which date is newer.
private let testNow = Date(timeIntervalSince1970: 0)

/// A new, empty database in memory. The test keeps the container in a variable
/// until its end, because the context stops working once the container is gone.
@MainActor
func makeTestContainer() throws -> ModelContainer {
    let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
    return try ModelContainer(for: Schema(storedModelTypes), configurations: [configuration])
}

@MainActor
struct SavedMovieTests {
    @Test func toggleSavesThenRemoves() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let matrix = testMovies[0]

        toggleSavedMovie(context, matrix, now: testNow)
        #expect(isMovieSaved(context, movieId: matrix.id))

        toggleSavedMovie(context, matrix, now: testNow)
        #expect(!isMovieSaved(context, movieId: matrix.id))
    }

    @Test func savedCopyKeepsEveryField() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let matrix = testMovies[0]

        toggleSavedMovie(context, matrix, now: testNow)
        let savedMovies = try context.fetch(FetchDescriptor<SavedMovie>())

        #expect(moviesFromSaved(savedMovies) == [matrix])
    }
}

/// The test start date plus whole minutes, so later searches are newer.
private func minute(_ minutes: Int) -> Date {
    return testNow.addingTimeInterval(TimeInterval(60 * minutes))
}

@MainActor
private func recentQueries(_ context: ModelContext) -> [String] {
    var queries: [String] = []
    for entry in recentSearches(context) {
        queries.append(entry.query)
    }
    return queries
}

@MainActor
struct SearchHistoryTests {
    @Test func newestSearchComesFirst() throws {
        let container = try makeTestContainer()
        let context = container.mainContext

        recordSearch(context, query: "matrix", now: minute(1))
        recordSearch(context, query: "alien", now: minute(2))

        #expect(recentQueries(context) == ["alien", "matrix"])
    }

    @Test func repeatedSearchMovesToTop() throws {
        let container = try makeTestContainer()
        let context = container.mainContext

        recordSearch(context, query: "matrix", now: minute(1))
        recordSearch(context, query: "alien", now: minute(2))
        recordSearch(context, query: "matrix", now: minute(3))

        #expect(recentQueries(context) == ["matrix", "alien"])
    }

    @Test func emptyAndSpacesAreNotRecorded() throws {
        let container = try makeTestContainer()
        let context = container.mainContext

        recordSearch(context, query: "", now: minute(1))
        recordSearch(context, query: "   ", now: minute(2))
        recordSearch(context, query: "  dune  ", now: minute(3))

        #expect(recentQueries(context) == ["dune"])
    }

    @Test func keepsOnlyRecentSearches() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let searchCount = maxSearchHistoryCount + 3

        for searchNumber in 1...searchCount {
            recordSearch(context, query: "movie \(searchNumber)", now: minute(searchNumber))
        }

        let entryCount = try context.fetchCount(FetchDescriptor<SearchHistoryEntry>())
        #expect(entryCount == maxSearchHistoryCount)
        #expect(recentQueries(context).first == "movie \(searchCount)")
    }

    @Test func clearRemovesEverything() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        recordSearch(context, query: "matrix", now: minute(1))
        recordSearch(context, query: "alien", now: minute(2))

        clearSearchHistory(context)

        #expect(recentSearches(context).isEmpty)
    }
}

private let testCacheKey = "popular"

@MainActor
struct ResponseCacheTests {
    @Test func missingKeyGivesEmptyData() throws {
        let container = try makeTestContainer()
        let context = container.mainContext

        #expect(cachedResponseData(context, key: testCacheKey).isEmpty)
    }

    @Test func storingAgainReplacesData() throws {
        let container = try makeTestContainer()
        let context = container.mainContext

        storeCachedResponse(context, key: testCacheKey, data: Data("old".utf8), now: minute(1))
        storeCachedResponse(context, key: testCacheKey, data: Data("new".utf8), now: minute(2))

        #expect(cachedResponseData(context, key: testCacheKey) == Data("new".utf8))
        #expect(try context.fetchCount(FetchDescriptor<CachedResponse>()) == 1)
    }

    @Test func freshAnswerIsReturnedAndCached() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let freshData = Data("fresh".utf8)

        let returnedData = try await fetchWithCacheFallback(context, key: testCacheKey) {
            freshData
        }

        #expect(returnedData == freshData)
        #expect(cachedResponseData(context, key: testCacheKey) == freshData)
    }

    @Test func cachedAnswerIsReturnedWhenOffline() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let cachedData = Data("cached".utf8)
        storeCachedResponse(context, key: testCacheKey, data: cachedData, now: minute(1))

        let returnedData = try await fetchWithCacheFallback(context, key: testCacheKey) {
            throw NoConnection()
        }

        #expect(returnedData == cachedData)
    }

    @Test func errorIsRethrownWhenNothingCached() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext

        await #expect(throws: NoConnection.self) {
            try await fetchWithCacheFallback(context, key: testCacheKey) {
                throw NoConnection()
            }
        }
    }
}
