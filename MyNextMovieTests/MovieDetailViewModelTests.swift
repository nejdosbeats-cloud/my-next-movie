import Testing

@testable import MyNextMovie

private let matrixMovieId = 603

@MainActor
struct MovieDetailViewModelTests {
    @Test func startsIdleWithEmptyDetails() {
        let loadDetails: MovieDetailsLoader = { _ in emptyMovieDetails }
        let viewModel = MovieDetailViewModel(movieId: matrixMovieId, loadDetails: loadDetails)

        #expect(viewModel.state == .idle)
        #expect(viewModel.details.credits.cast.isEmpty)
    }

    @Test func loadsDetailsOfItsMovie() async {
        var receivedMovieId = 0
        let loadDetails: MovieDetailsLoader = { movieId in
            receivedMovieId = movieId
            return testMovieDetails
        }
        let viewModel = MovieDetailViewModel(movieId: matrixMovieId, loadDetails: loadDetails)

        await viewModel.load()

        #expect(receivedMovieId == matrixMovieId)
        #expect(viewModel.state == .loaded)
        #expect(viewModel.details.tagline == testMovieDetails.tagline)
    }

    @Test func showsErrorWhenLoadingFails() async {
        let loadDetails: MovieDetailsLoader = { _ in throw NoConnection() }
        let viewModel = MovieDetailViewModel(movieId: matrixMovieId, loadDetails: loadDetails)

        await viewModel.load()

        #expect(viewModel.state == .failed)
        #expect(viewModel.errorMessage == "No connection")
    }

    @Test func cancelledLoadGoesBackToIdle() async {
        let loadDetails: MovieDetailsLoader = { _ in throw CancellationError() }
        let viewModel = MovieDetailViewModel(movieId: matrixMovieId, loadDetails: loadDetails)

        await viewModel.load()

        #expect(viewModel.state == .idle)
        #expect(viewModel.errorMessage.isEmpty)
    }

    @Test func loadIfNeededLoadsOnlyOnce() async {
        var loadCount = 0
        let loadDetails: MovieDetailsLoader = { _ in
            loadCount += 1
            return testMovieDetails
        }
        let viewModel = MovieDetailViewModel(movieId: matrixMovieId, loadDetails: loadDetails)

        await viewModel.loadIfNeeded()
        await viewModel.loadIfNeeded()

        #expect(loadCount == 1)
    }
}
