import Foundation

/// TMDB image server address for actor photos 185 pixels wide.
let tmdbProfileBaseURL = "https://image.tmdb.org/t/p/w185"

/// TMDB image server address for streaming service logos 92 pixels wide.
let tmdbLogoBaseURL = "https://image.tmdb.org/t/p/w92"

let youTubeWatchBaseURL = "https://www.youtube.com/watch?v="

let directorJob = "Director"
let videoSiteYouTube = "YouTube"
let videoTypeTrailer = "Trailer"

/// The country used when the phone settings have none.
let defaultWatchRegionCode = "PL"

let minutesPerHour = 60
let directorNamesSeparator = ", "

/// Details of one movie from `/movie/{id}` with `append_to_response`.
/// TMDB JSON keys are snake_case. Decode them with `.convertFromSnakeCase`.
nonisolated struct MovieDetails: Decodable {
    let id: Int
    let tagline: String
    let runtime: Int?  // nil for announced movies
    let credits: Credits
    let videos: VideoList
    let releaseDates: ReleaseDateList
    let watchProviders: WatchProviderList
    let recommendations: TMDBMoviePage

    /// `watch/providers` has a slash, so it cannot be a Swift field name.
    /// With `CodingKeys` every field must be listed, also those with an unchanged name.
    /// The raw values are the keys after `.convertFromSnakeCase`, e.g. `release_dates` -> `releaseDates`.
    enum CodingKeys: String, CodingKey {
        case id
        case tagline
        case runtime
        case credits
        case videos
        case releaseDates
        case watchProviders = "watch/providers"
        case recommendations
    }
}

nonisolated struct Credits: Decodable {
    let cast: [CastMember]
    let crew: [CrewMember]
}

nonisolated struct CastMember: Decodable, Identifiable {
    let id: Int
    let name: String
    let character: String
    let profilePath: String?  // nil when TMDB has no photo
}

nonisolated struct CrewMember: Decodable {
    let id: Int
    let name: String
    let job: String
}

nonisolated struct VideoList: Decodable {
    let results: [Video]
}

nonisolated struct Video: Decodable {
    let key: String  // the YouTube id, e.g. "vKQi3bBA1y8"
    let site: String
    let type: String
    let official: Bool
}

nonisolated struct ReleaseDateList: Decodable {
    let results: [CountryReleaseDates]
}

nonisolated struct CountryReleaseDates: Decodable {
    let countryCode: String
    let releaseDates: [ReleaseDate]

    /// `iso_3166_1` becomes `iso31661` after `.convertFromSnakeCase`.
    enum CodingKeys: String, CodingKey {
        case countryCode = "iso31661"
        case releaseDates
    }
}

nonisolated struct ReleaseDate: Decodable {
    let certification: String  // "16", "R", or "" when unknown
}

nonisolated struct WatchProviderList: Decodable {
    /// The key is a country code, e.g. "PL".
    let results: [String: CountryWatchProviders]
}

/// Streaming services in one country. TMDB leaves out the lists the country does not have.
nonisolated struct CountryWatchProviders: Decodable {
    let link: String
    let flatrate: [WatchProvider]?
    let rent: [WatchProvider]?
    let buy: [WatchProvider]?
}

nonisolated struct WatchProvider: Decodable, Identifiable {
    let providerId: Int
    let providerName: String
    let logoPath: String?

    var id: Int {
        return providerId
    }
}

/// Shown until the real details arrive.
let emptyMovieDetails = MovieDetails(
    id: 0,
    tagline: "",
    runtime: nil,
    credits: Credits(cast: [], crew: []),
    videos: VideoList(results: []),
    releaseDates: ReleaseDateList(results: []),
    watchProviders: WatchProviderList(results: [:]),
    recommendations: TMDBMoviePage(results: [])
)

/// For a country without streaming data.
let noWatchProviders = CountryWatchProviders(link: "", flatrate: nil, rent: nil, buy: nil)

/// The country from the phone settings, `defaultWatchRegionCode` when it has none.
let watchRegionCode = Locale.current.region?.identifier ?? defaultWatchRegionCode

/// 136 -> "2h 16m", 45 -> "45m", "" when unknown or 0.
func formattedRuntime(_ details: MovieDetails) -> String {
    guard let runtime = details.runtime, runtime > 0 else {
        return ""
    }
    let hours = runtime / minutesPerHour
    let minutes = runtime % minutesPerHour
    if hours == 0 {
        return "\(minutes)m"
    }
    return "\(hours)h \(minutes)m"
}

/// Directors, each once: TMDB often lists one person in several jobs or twice in one.
func directorNames(_ details: MovieDetails) -> String {
    var names: [String] = []
    for crewMember in details.credits.crew {
        if crewMember.job == directorJob && !names.contains(crewMember.name) {
            names.append(crewMember.name)
        }
    }
    return names.joined(separator: directorNamesSeparator)
}

/// The first non-empty age rating in the country, "" when there is none.
func ageCertification(_ details: MovieDetails, regionCode: String) -> String {
    for country in details.releaseDates.results {
        if country.countryCode != regionCode {
            continue
        }
        for releaseDate in country.releaseDates {
            if !releaseDate.certification.isEmpty {
                return releaseDate.certification
            }
        }
    }
    return ""
}

/// The YouTube key of a trailer: an official one first, otherwise the first unofficial one.
func trailerKey(_ details: MovieDetails) -> String {
    var firstUnofficialKey = ""
    for video in details.videos.results {
        if video.site != videoSiteYouTube || video.type != videoTypeTrailer {
            continue
        }
        if video.official {
            return video.key
        }
        if firstUnofficialKey.isEmpty {
            firstUnofficialKey = video.key
        }
    }
    return firstUnofficialKey
}

func trailerURL(_ details: MovieDetails) -> URL? {
    let key = trailerKey(details)
    if key.isEmpty {
        return nil
    }
    return URL(string: youTubeWatchBaseURL + key)
}

func hasTrailer(_ details: MovieDetails) -> Bool {
    return trailerURL(details) != nil
}

/// "1999 · ★ 8.2 · 2h 16m · 16", without the parts that are missing.
/// Before the details load it is the same as `yearAndRating`.
func movieFactsLine(_ movie: Movie, _ details: MovieDetails, regionCode: String) -> String {
    var parts = [yearAndRating(movie)]
    let runtime = formattedRuntime(details)
    if !runtime.isEmpty {
        parts.append(runtime)
    }
    let certification = ageCertification(details, regionCode: regionCode)
    if !certification.isEmpty {
        parts.append(certification)
    }
    return parts.joined(separator: textSeparator)
}

func watchProviders(_ details: MovieDetails, regionCode: String) -> CountryWatchProviders {
    return details.watchProviders.results[regionCode] ?? noWatchProviders
}

func hasWatchProviders(_ countryProviders: CountryWatchProviders) -> Bool {
    let streamCount = countryProviders.flatrate?.count ?? 0
    let rentCount = countryProviders.rent?.count ?? 0
    let buyCount = countryProviders.buy?.count ?? 0
    return streamCount + rentCount + buyCount > 0
}

func profileURL(_ castMember: CastMember) -> URL? {
    return tmdbImageURL(base: tmdbProfileBaseURL, path: castMember.profilePath)
}

func logoURL(_ provider: WatchProvider) -> URL? {
    return tmdbImageURL(base: tmdbLogoBaseURL, path: provider.logoPath)
}

/// Like `posterURL`: nil when the path is missing or empty.
private func tmdbImageURL(base: String, path: String?) -> URL? {
    let imagePath = path ?? ""
    if imagePath.isEmpty {
        return nil
    }
    return URL(string: base + imagePath)
}
