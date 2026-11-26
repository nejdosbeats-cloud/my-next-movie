import Foundation

@testable import MyNextMovie

/// Movies written into the tests, so no test needs the network.
/// The poster paths are real TMDB ones.
@MainActor
let testMovies: [Movie] = [
    Movie(
        id: 603,
        title: "The Matrix",
        overview: "A hacker named Neo learns that the world he lives in is a simulation.",
        releaseDate: "1999-03-31",
        posterPath: "/dXNAPwY7VrqMAo51EKhhCJfaGb5.jpg",
        voteAverage: 8.2,
        genreIds: [genreIdAction, genreIdScienceFiction]
    ),
    Movie(
        id: 27205,
        title: "Inception",
        overview: "A thief who steals secrets from dreams is asked to plant an idea instead.",
        releaseDate: "2010-07-15",
        posterPath: "/xlaY2zyzMfkhk0HSC5VUwzoZPU1.jpg",
        voteAverage: 8.4,
        genreIds: [genreIdAction, genreIdScienceFiction, genreIdAdventure]
    ),
    Movie(
        id: 157336,
        title: "Interstellar",
        overview:
            "A team of astronauts travels through a wormhole to find a new home for humanity.",
        releaseDate: "2014-11-05",
        posterPath: "/yQvGrMoipbRoddT0ZR8tPoR7NfX.jpg",
        voteAverage: 8.4,
        genreIds: [genreIdAdventure, genreIdDrama, genreIdScienceFiction]
    ),
    Movie(
        id: 680,
        title: "Pulp Fiction",
        overview: "Several intertwined stories from the Los Angeles criminal underworld.",
        releaseDate: "1994-09-10",
        posterPath: "/vQWk5YBFWF4bZaofAbv0tShwBvQ.jpg",
        voteAverage: 8.5,
        genreIds: [genreIdThriller, genreIdCrime]
    ),
    Movie(
        id: 129,
        title: "Spirited Away",
        overview: "Ten-year-old Chihiro wanders into a world of spirits and must save her parents.",
        releaseDate: "2001-07-20",
        posterPath: "/jUo8cNmU400WtZiJss45HNXlQ2e.jpg",
        voteAverage: 8.5,
        genreIds: [genreIdAnimation, genreIdFamily, genreIdFantasy]
    ),
    Movie(
        id: 546554,
        title: "Knives Out",
        overview: "A detective looks into the death of a crime novelist at his family estate.",
        releaseDate: "2019-11-27",
        posterPath: "/pThyQovXQrw2m0s9x82twj48Jq4.jpg",
        voteAverage: 7.8,
        genreIds: [genreIdComedy, genreIdCrime, genreIdMystery]
    ),
    Movie(
        id: 597,
        title: "Titanic",
        overview: "A young aristocrat falls in love with a poor artist aboard an ill-fated ship.",
        releaseDate: "1997-12-18",
        posterPath: "/9xjZS2rlVxm8SFx8kPC3aIGCOYQ.jpg",
        voteAverage: 7.9,
        genreIds: [genreIdDrama, genreIdRomance]
    ),
]

/// Shortened details of The Matrix, for `MovieDetailViewModelTests`.
@MainActor
let testMovieDetails = MovieDetails(
    id: 603,
    tagline: "Believe the unbelievable.",
    runtime: 136,
    credits: Credits(
        cast: [
            CastMember(id: 6384, name: "Keanu Reeves", character: "Neo", profilePath: nil)
        ],
        crew: [
            CrewMember(id: 9340, name: "Lana Wachowski", job: directorJob),
            CrewMember(id: 9339, name: "Lilly Wachowski", job: directorJob),
        ]
    ),
    videos: VideoList(results: [
        Video(key: "vKQi3bBA1y8", site: videoSiteYouTube, type: videoTypeTrailer, official: true)
    ]),
    releaseDates: ReleaseDateList(results: [
        CountryReleaseDates(countryCode: "PL", releaseDates: [ReleaseDate(certification: "16")])
    ]),
    watchProviders: WatchProviderList(results: [:]),
    recommendations: TMDBMoviePage(results: [])
)
