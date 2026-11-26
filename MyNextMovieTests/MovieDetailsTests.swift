import Foundation
import Testing

@testable import MyNextMovie

private let officialTrailerKey = "vKQi3bBA1y8"
private let unofficialTrailerKey = "fanMadeTrailer"

/// A shortened `/movie/603` response with `append_to_response`. It has the tricky cases:
/// an actor without a photo, a director listed twice, an unofficial trailer before the official
/// one, an empty Polish certification before "16", and in Poland only stream and rent services.
private let matrixDetailsJSON = """
    {
      "id": 603,
      "tagline": "Believe the unbelievable.",
      "runtime": 136,
      "credits": {
        "cast": [
          {"id": 6384, "name": "Keanu Reeves", "character": "Neo", "profile_path": "/8RZL.jpg"},
          {"id": 530, "name": "Carrie-Anne Moss", "character": "Trinity", "profile_path": null}
        ],
        "crew": [
          {"id": 9340, "name": "Lana Wachowski", "job": "Director"},
          {"id": 9339, "name": "Lilly Wachowski", "job": "Director"},
          {"id": 9340, "name": "Lana Wachowski", "job": "Writer"},
          {"id": 9340, "name": "Lana Wachowski", "job": "Director"}
        ]
      },
      "videos": {
        "results": [
          {"key": "teaser", "site": "YouTube", "type": "Teaser", "official": true},
          {"key": "fanMadeTrailer", "site": "YouTube", "type": "Trailer", "official": false},
          {"key": "vKQi3bBA1y8", "site": "YouTube", "type": "Trailer", "official": true}
        ]
      },
      "release_dates": {
        "results": [
          {"iso_3166_1": "US", "release_dates": [{"certification": "R"}]},
          {"iso_3166_1": "PL", "release_dates": [{"certification": ""}, {"certification": "16"}]}
        ]
      },
      "watch/providers": {
        "results": {
          "PL": {
            "link": "https://www.themoviedb.org/movie/603-the-matrix/watch?locale=PL",
            "flatrate": [{"provider_id": 119, "provider_name": "Prime Video", "logo_path": "/a.png"}],
            "rent": [{"provider_id": 2, "provider_name": "Apple TV", "logo_path": null}]
          }
        }
      },
      "recommendations": {
        "results": [
          {
            "id": 604,
            "title": "The Matrix Reloaded",
            "overview": "Neo and the rebels fight the machines.",
            "release_date": "2003-05-15",
            "poster_path": "/9TGHDvWrqKBzwDxDodHYXEmOE6J.jpg",
            "vote_average": 7.1,
            "genre_ids": [12, 28, 53, 878]
          }
        ]
      }
    }
    """

/// A movie TMDB has announced but not released: no runtime and empty lists.
private let announcedMovieJSON = """
    {
      "id": 1,
      "tagline": "",
      "runtime": null,
      "credits": {"cast": [], "crew": []},
      "videos": {"results": []},
      "release_dates": {"results": []},
      "watch/providers": {"results": {}},
      "recommendations": {"results": []}
    }
    """

@MainActor
struct MovieDetailsDecodingTests {
    @Test func decodesTaglineAndRuntime() throws {
        let details = try decodeMatrixDetails()

        #expect(details.id == 603)
        #expect(details.tagline == "Believe the unbelievable.")
        #expect(details.runtime == 136)
    }

    @Test func decodesCastWithAndWithoutPhoto() throws {
        let cast = try decodeMatrixDetails().credits.cast

        #expect(cast.count == 2)
        #expect(cast[0].profilePath == "/8RZL.jpg")
        #expect(cast[1].profilePath == nil)
    }

    @Test func decodesWatchProvidersUnderSlashKey() throws {
        let polishProviders = try #require(decodeMatrixDetails().watchProviders.results["PL"])

        #expect(polishProviders.flatrate?.first?.providerName == "Prime Video")
        #expect(polishProviders.rent?.count == 1)
        #expect(polishProviders.buy == nil)
    }

    @Test func decodesCountryCodeOfReleaseDates() throws {
        let countries = try decodeMatrixDetails().releaseDates.results
        #expect(countries[1].countryCode == "PL")
    }

    @Test func decodesRecommendationsAsMovies() throws {
        let recommendations = try decodeMatrixDetails().recommendations.results

        #expect(recommendations.count == 1)
        #expect(recommendations[0].title == "The Matrix Reloaded")
        #expect(recommendations[0].releaseDate == "2003-05-15")
    }

    @Test func decodesAnnouncedMovieWithoutRuntime() throws {
        let details = try decodeTMDBMovieDetails(Data(announcedMovieJSON.utf8))

        #expect(details.runtime == nil)
        #expect(formattedRuntime(details) == "")
        #expect(!hasWatchProviders(watchProviders(details, regionCode: "PL")))
    }
}

@MainActor
struct MovieDetailsTests {
    // MARK: Runtime

    @Test func runtimeInHoursAndMinutes() {
        #expect(formattedRuntime(makeMovieDetails(runtime: 136)) == "2h 16m")
        #expect(formattedRuntime(makeMovieDetails(runtime: 120)) == "2h 0m")
    }

    @Test func runtimeUnderAnHourHasOnlyMinutes() {
        #expect(formattedRuntime(makeMovieDetails(runtime: 45)) == "45m")
    }

    @Test func runtimeIsEmptyWhenUnknown() {
        #expect(formattedRuntime(makeMovieDetails(runtime: nil)) == "")
        #expect(formattedRuntime(makeMovieDetails(runtime: 0)) == "")
    }

    // MARK: Directors

    @Test func directorsAreListedOnceEach() throws {
        let details = try decodeMatrixDetails()
        #expect(directorNames(details) == "Lana Wachowski, Lilly Wachowski")
    }

    @Test func directorsAreEmptyWithoutDirector() {
        #expect(directorNames(makeMovieDetails()) == "")
    }

    // MARK: Certification

    @Test func certificationSkipsEmptyOnes() throws {
        let details = try decodeMatrixDetails()

        #expect(ageCertification(details, regionCode: "PL") == "16")
        #expect(ageCertification(details, regionCode: "US") == "R")
    }

    @Test func certificationIsEmptyForOtherCountry() throws {
        let details = try decodeMatrixDetails()
        #expect(ageCertification(details, regionCode: "DE") == "")
    }

    // MARK: Trailer

    @Test func officialTrailerWins() throws {
        let details = try decodeMatrixDetails()
        #expect(trailerKey(details) == officialTrailerKey)
    }

    @Test func unofficialTrailerWhenNoOfficial() {
        let unofficialTrailer = makeTrailer(key: unofficialTrailerKey, official: false)
        let details = makeMovieDetails(videos: [unofficialTrailer])

        #expect(trailerKey(details) == unofficialTrailerKey)
    }

    @Test func trailerOnOtherSiteIsSkipped() {
        let vimeoTrailer = makeTrailer(key: officialTrailerKey, official: true, site: "Vimeo")
        let details = makeMovieDetails(videos: [vimeoTrailer])

        #expect(trailerKey(details) == "")
        #expect(!hasTrailer(details))
    }

    @Test func trailerURLPointsToYouTube() throws {
        let details = try decodeMatrixDetails()
        let expectedAddress = URL(string: "https://www.youtube.com/watch?v=" + officialTrailerKey)

        #expect(trailerURL(details) == expectedAddress)
    }

    // MARK: Facts line

    @Test func factsLineAddsRuntimeAndCertification() throws {
        let matrix = makeMovie(releaseDate: "1999-03-31", voteAverage: 8.2)
        let details = try decodeMatrixDetails()

        #expect(movieFactsLine(matrix, details, regionCode: "PL") == "1999 · ★ 8.2 · 2h 16m · 16")
    }

    @Test func factsLineBeforeDetailsLoad() {
        let matrix = makeMovie(releaseDate: "1999-03-31", voteAverage: 8.2)
        #expect(movieFactsLine(matrix, emptyMovieDetails, regionCode: "PL") == "1999 · ★ 8.2")
    }

    // MARK: Images

    @Test func profileURLIsNilWithoutPhoto() throws {
        let cast = try decodeMatrixDetails().credits.cast

        #expect(profileURL(cast[0]) == URL(string: tmdbProfileBaseURL + "/8RZL.jpg"))
        #expect(profileURL(cast[1]) == nil)
    }
}

@MainActor
private func decodeMatrixDetails() throws -> MovieDetails {
    return try decodeTMDBMovieDetails(Data(matrixDetailsJSON.utf8))
}

/// Short details for testing one function, like `makeMovie` in `MovieTests.swift`.
@MainActor
private func makeMovieDetails(runtime: Int? = nil, videos: [Video] = []) -> MovieDetails {
    return MovieDetails(
        id: 1,
        tagline: "",
        runtime: runtime,
        credits: Credits(cast: [], crew: []),
        videos: VideoList(results: videos),
        releaseDates: ReleaseDateList(results: []),
        watchProviders: WatchProviderList(results: [:]),
        recommendations: TMDBMoviePage(results: [])
    )
}

private func makeTrailer(key: String, official: Bool, site: String = "YouTube") -> Video {
    return Video(key: key, site: site, type: "Trailer", official: official)
}
