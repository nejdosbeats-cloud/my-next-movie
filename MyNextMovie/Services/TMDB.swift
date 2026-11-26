import Foundation
import SwiftData

// TMDB API address parts.
// See https://developer.themoviedb.org/reference/intro/getting-started
let tmdbScheme = "https"
let tmdbHost = "api.themoviedb.org"
let tmdbPopularPath = "/3/movie/popular"
let tmdbSearchPath = "/3/search/movie"
let tmdbDiscoverPath = "/3/discover/movie"
let tmdbMovieDetailsPathPrefix = "/3/movie/"

// TMDB query parameter names.
let tmdbParameterAPIKey = "api_key"
let tmdbParameterQuery = "query"
let tmdbParameterGenres = "with_genres"
let tmdbParameterAppendToResponse = "append_to_response"

/// Parts glued to the details response, so one request brings everything the screen shows.
/// See https://developer.themoviedb.org/docs/append-to-response
let tmdbDetailsAppendedParts = [
    "credits",
    "videos",
    "release_dates",
    "watch/providers",
    "recommendations",
]
let tmdbAppendedPartsSeparator = ","

let httpStatusOK = 200
let httpStatusUnauthorized = 401

let missingAPIKeyMessage = "Missing TMDB API key. Add it to Config/Secrets.xcconfig."
let rejectedAPIKeyMessage = "TMDB rejected the API key. Check it in Config/Secrets.xcconfig."
let invalidAddressMessage = "Could not build the TMDB address."
let notHTTPResponseMessage = "TMDB sent a response that is not HTTP."

/// One page of a TMDB movie list. TMDB also sends `page` and `total_pages`, which the app skips.
nonisolated struct TMDBMoviePage: Decodable {
    let results: [Movie]
}

/// An error with a message for the screen. `error.localizedDescription` returns `message`.
nonisolated struct TMDBError: LocalizedError {
    let message: String

    var errorDescription: String? {
        return message
    }
}

// MARK: - Addresses

/// TMDB address with `api_key` as the first parameter, then `parameters`.
/// `URLComponents` percent-encodes the values, e.g. a space becomes %20.
func tmdbURL(path: String, parameters: [URLQueryItem], apiKey: String) -> URL? {
    var components = URLComponents()
    components.scheme = tmdbScheme
    components.host = tmdbHost
    components.path = path
    components.queryItems = [URLQueryItem(name: tmdbParameterAPIKey, value: apiKey)] + parameters
    return components.url
}

func tmdbPopularURL(apiKey: String) -> URL? {
    return tmdbURL(path: tmdbPopularPath, parameters: [], apiKey: apiKey)
}

/// With a query: `/search/movie`, which cannot filter by genre.
/// Without one: `/discover/movie` with the genre.
func tmdbSearchURL(query: String, genreId: Int, apiKey: String) -> URL? {
    if !query.isEmpty {
        let queryParameter = URLQueryItem(name: tmdbParameterQuery, value: query)
        return tmdbURL(path: tmdbSearchPath, parameters: [queryParameter], apiKey: apiKey)
    }
    var discoverParameters: [URLQueryItem] = []
    if genreId != noGenreId {
        discoverParameters.append(URLQueryItem(name: tmdbParameterGenres, value: String(genreId)))
    }
    return tmdbURL(path: tmdbDiscoverPath, parameters: discoverParameters, apiKey: apiKey)
}

func tmdbMovieDetailsURL(movieId: Int, apiKey: String) -> URL? {
    let appendedParts = tmdbDetailsAppendedParts.joined(separator: tmdbAppendedPartsSeparator)
    let appendParameter = URLQueryItem(name: tmdbParameterAppendToResponse, value: appendedParts)
    let detailsPath = tmdbMovieDetailsPathPrefix + String(movieId)
    return tmdbURL(path: detailsPath, parameters: [appendParameter], apiKey: apiKey)
}

// MARK: - Responses

/// TMDB keys are snake_case (`release_date`), Swift fields camelCase (`releaseDate`).
func makeTMDBDecoder() -> JSONDecoder {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    return decoder
}

func decodeTMDBMovies(_ data: Data) throws -> [Movie] {
    return try makeTMDBDecoder().decode(TMDBMoviePage.self, from: data).results
}

func decodeTMDBMovieDetails(_ data: Data) throws -> MovieDetails {
    return try makeTMDBDecoder().decode(MovieDetails.self, from: data)
}

/// `URLSession` does not throw for error codes such as 404, so the code is checked here.
func checkTMDBResponse(_ response: URLResponse) throws {
    guard let httpResponse = response as? HTTPURLResponse else {
        throw TMDBError(message: notHTTPResponseMessage)
    }
    if httpResponse.statusCode == httpStatusUnauthorized {
        throw TMDBError(message: rejectedAPIKeyMessage)
    }
    if httpResponse.statusCode != httpStatusOK {
        throw TMDBError(message: "TMDB request failed with status \(httpResponse.statusCode).")
    }
}

// MARK: - Requests

/// Has the type `MovieLoader`.
func fetchPopularMovies() async throws -> [Movie] {
    let apiKey = try requireTMDBAPIKey()
    let data = try await fetchTMDBData(tmdbPopularURL(apiKey: apiKey))
    return try decodeTMDBMovies(data)
}

/// Has the type `MovieSearch`.
func searchTMDBMovies(query: String, genreId: Int) async throws -> [Movie] {
    let apiKey = try requireTMDBAPIKey()
    let trimmedQuery = query.trimmingCharacters(in: .whitespaces)
    let searchURL = tmdbSearchURL(query: trimmedQuery, genreId: genreId, apiKey: apiKey)
    let data = try await fetchTMDBData(searchURL)
    let foundMovies = try decodeTMDBMovies(data)
    // `/search/movie` ignores the genre, so filter it here. The text is already matched by TMDB.
    return filterMovies(foundMovies, query: "", genreId: genreId)
}

/// Has the type `MovieDetailsLoader`.
func fetchMovieDetails(movieId: Int) async throws -> MovieDetails {
    let apiKey = try requireTMDBAPIKey()
    let data = try await fetchTMDBData(tmdbMovieDetailsURL(movieId: movieId, apiKey: apiKey))
    return try decodeTMDBMovieDetails(data)
}

// MARK: - Requests with the cache

// Keys of the cached answers. Search has no cache: offline it would not find new movies anyway.
let tmdbCacheKeyPopular = "popular"
let tmdbCacheKeyMovieDetailsPrefix = "movie/"

/// Like `fetchPopularMovies`, but shows the last answer when the request fails.
func loadPopularMovies(cache: ModelContext) async throws -> [Movie] {
    let data = try await fetchWithCacheFallback(cache, key: tmdbCacheKeyPopular) {
        let apiKey = try requireTMDBAPIKey()
        return try await fetchTMDBData(tmdbPopularURL(apiKey: apiKey))
    }
    return try decodeTMDBMovies(data)
}

/// Like `fetchMovieDetails`, but shows the last answer for this movie when the request fails.
func loadTMDBMovieDetails(movieId: Int, cache: ModelContext) async throws -> MovieDetails {
    let cacheKey = tmdbCacheKeyMovieDetailsPrefix + String(movieId)
    let data = try await fetchWithCacheFallback(cache, key: cacheKey) {
        let apiKey = try requireTMDBAPIKey()
        return try await fetchTMDBData(tmdbMovieDetailsURL(movieId: movieId, apiKey: apiKey))
    }
    return try decodeTMDBMovieDetails(data)
}

private func requireTMDBAPIKey() throws -> String {
    let apiKey = tmdbAPIKey()
    if apiKey.isEmpty {
        throw TMDBError(message: missingAPIKeyMessage)
    }
    return apiKey
}

/// Sends a GET request, checks the status code and returns the body.
private func fetchTMDBData(_ address: URL?) async throws -> Data {
    guard let address else {
        throw TMDBError(message: invalidAddressMessage)
    }
    let (data, response) = try await URLSession.shared.data(from: address)
    try checkTMDBResponse(response)
    return data
}
