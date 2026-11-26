import Foundation
import Testing

@testable import MyNextMovie

private let testAPIKey = "test-key"

/// A shortened `/movie/popular` response: one movie with a poster, one without.
private let popularMoviesJSON = """
    {
      "page": 1,
      "results": [
        {
          "id": 603,
          "title": "The Matrix",
          "overview": "A hacker learns that the world is a simulation.",
          "release_date": "1999-03-31",
          "poster_path": "/f89U3ADr1oiB1s9GkdPOEpXUk5H.jpg",
          "vote_average": 8.2,
          "genre_ids": [28, 878]
        },
        {
          "id": 1,
          "title": "No Poster",
          "overview": "",
          "release_date": "",
          "poster_path": null,
          "vote_average": 0,
          "genre_ids": []
        }
      ]
    }
    """

/// What TMDB sends instead of a movie list, e.g. for a wrong key.
private let errorJSON = """
    {"status_code": 7, "status_message": "Invalid API key: You must be granted a valid key."}
    """

@MainActor
struct TMDBTests {
    // MARK: Decoding

    @Test func decodesSnakeCaseKeys() throws {
        let movies = try decodeTMDBMovies(Data(popularMoviesJSON.utf8))
        let matrix = try #require(movies.first)

        #expect(matrix.id == 603)
        #expect(matrix.title == "The Matrix")
        #expect(matrix.releaseDate == "1999-03-31")
        #expect(matrix.posterPath == "/f89U3ADr1oiB1s9GkdPOEpXUk5H.jpg")
        #expect(matrix.voteAverage == 8.2)
        #expect(matrix.genreIds == [genreIdAction, genreIdScienceFiction])
    }

    @Test func decodesMissingPosterAsNil() throws {
        let movies = try decodeTMDBMovies(Data(popularMoviesJSON.utf8))

        #expect(movies.count == 2)
        #expect(movies[1].posterPath == nil)
    }

    @Test func decodingFailsForOtherJSON() {
        #expect(throws: DecodingError.self) {
            try decodeTMDBMovies(Data(errorJSON.utf8))
        }
    }

    // MARK: Addresses

    @Test func popularURLHasAPIKey() throws {
        let popularURL = try #require(tmdbPopularURL(apiKey: testAPIKey))
        let expectedAddress = "https://api.themoviedb.org/3/movie/popular?api_key=test-key"
        #expect(popularURL.absoluteString == expectedAddress)
    }

    @Test func searchWithTextUsesSearchEndpoint() throws {
        let searchURL = try #require(
            tmdbSearchURL(query: "matrix", genreId: noGenreId, apiKey: testAPIKey)
        )

        #expect(searchURL.path() == "/3/search/movie")
        #expect(queryValue(tmdbParameterQuery, in: searchURL) == "matrix")
    }

    @Test func searchWithGenreOnlyUsesDiscoverEndpoint() throws {
        let searchURL = try #require(
            tmdbSearchURL(query: "", genreId: genreIdAnimation, apiKey: testAPIKey)
        )

        #expect(searchURL.path() == "/3/discover/movie")
        #expect(queryValue(tmdbParameterGenres, in: searchURL) == String(genreIdAnimation))
        #expect(queryValue(tmdbParameterQuery, in: searchURL) == nil)
    }

    @Test func searchTextIsPercentEncoded() throws {
        let searchURL = try #require(
            tmdbSearchURL(query: "pan tadeusz", genreId: noGenreId, apiKey: testAPIKey)
        )
        #expect(searchURL.absoluteString.contains("query=pan%20tadeusz"))
    }

    @Test func detailsURLAppendsEveryPart() throws {
        let detailsURL = try #require(tmdbMovieDetailsURL(movieId: 603, apiKey: testAPIKey))
        let appendedParts = try #require(queryValue(tmdbParameterAppendToResponse, in: detailsURL))

        #expect(detailsURL.path() == "/3/movie/603")
        #expect(appendedParts == "credits,videos,release_dates,watch/providers,recommendations")
    }

    // MARK: Status codes

    @Test func okResponsePasses() throws {
        try checkTMDBResponse(makeResponse(statusCode: httpStatusOK))
    }

    @Test func unauthorizedResponseMentionsAPIKey() throws {
        let response = try makeResponse(statusCode: httpStatusUnauthorized)

        let thrownError = #expect(throws: TMDBError.self) {
            try checkTMDBResponse(response)
        }

        #expect(thrownError?.message.contains("API key") == true)
    }

    @Test func otherErrorResponseShowsStatus() throws {
        let response = try makeResponse(statusCode: 404)

        let thrownError = #expect(throws: TMDBError.self) {
            try checkTMDBResponse(response)
        }

        #expect(thrownError?.message.contains("404") == true)
    }
}

/// The value of one query parameter in the address, nil when it is missing.
private func queryValue(_ parameterName: String, in address: URL) -> String? {
    let queryItems = URLComponents(url: address, resolvingAgainstBaseURL: false)?.queryItems ?? []
    for queryItem in queryItems {
        if queryItem.name == parameterName {
            return queryItem.value
        }
    }
    return nil
}

@MainActor
private func makeResponse(statusCode: Int) throws -> HTTPURLResponse {
    let address = try #require(tmdbPopularURL(apiKey: testAPIKey))
    let response = HTTPURLResponse(
        url: address,
        statusCode: statusCode,
        httpVersion: nil,
        headerFields: nil
    )
    return try #require(response)
}
