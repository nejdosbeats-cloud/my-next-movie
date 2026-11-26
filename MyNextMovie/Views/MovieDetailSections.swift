import SwiftUI

/// At most this many actors in the cast row. TMDB sends the whole cast, often over 50 people.
private let maxCastMembers = 15

private let castPhotoSize: CGFloat = 80
private let castNameMaxLines = 2
private let providerLogoSize: CGFloat = 50
private let providerLogoCornerRadius: CGFloat = 10
private let providerNameWidth: CGFloat = 70
private let providerNameMaxLines = 2
private let recommendationCardWidth: CGFloat = 140

private let symbolNameTrailer = "play.fill"
private let symbolNamePersonPlaceholder = "person.fill"

/// The sections under the movie info. Each one shows only when it has data.
struct MovieDetailSections: View {
    let details: MovieDetails

    var body: some View {
        let countryProviders = watchProviders(details, regionCode: watchRegionCode)

        VStack(alignment: .leading, spacing: spacingHuge) {
            if let trailerAddress = trailerURL(details) {
                TrailerButton(trailerAddress: trailerAddress)
            }
            if !details.credits.cast.isEmpty {
                CastSection(cast: Array(details.credits.cast.prefix(maxCastMembers)))
            }
            if hasWatchProviders(countryProviders) {
                WhereToWatchSection(countryProviders: countryProviders)
            }
            if !details.recommendations.results.isEmpty {
                MoreLikeThisSection(movies: details.recommendations.results)
            }
        }
        .padding(.horizontal)
    }
}

/// Opens the trailer in YouTube.
private struct TrailerButton: View {
    let trailerAddress: URL

    var body: some View {
        Link(destination: trailerAddress) {
            Label("Watch Trailer", systemImage: symbolNameTrailer)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
    }
}

private struct SectionHeader: View {
    let title: LocalizedStringKey

    var body: some View {
        Text(title)
            .font(.title3.bold())
    }
}

// MARK: - Cast

private struct CastSection: View {
    let cast: [CastMember]

    var body: some View {
        VStack(alignment: .leading, spacing: spacingMedium) {
            SectionHeader(title: "Cast")
            ScrollView(.horizontal, showsIndicators: false) {
                castRow
            }
            .scrollClipDisabled()
        }
    }

    private var castRow: some View {
        HStack(alignment: .top, spacing: spacingLarge) {
            ForEach(cast) { castMember in
                CastMemberView(castMember: castMember)
            }
        }
    }
}

/// A round photo with the name and the character under it.
private struct CastMemberView: View {
    let castMember: CastMember

    var body: some View {
        VStack(spacing: spacingExtraSmall) {
            photo
            Text(castMember.name)
                .font(.caption.weight(.semibold))
                .lineLimit(castNameMaxLines)
            Text(castMember.character)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(castNameMaxLines)
        }
        .multilineTextAlignment(.center)
        .frame(width: castPhotoSize)
    }

    /// `AsyncImage` shows the placeholder also when the URL is nil, i.e. the actor has no photo.
    private var photo: some View {
        AsyncImage(url: profileURL(castMember)) { loadedImage in
            loadedImage.resizable().scaledToFill()
        } placeholder: {
            Image(systemName: symbolNamePersonPlaceholder)
                .font(.title)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.quaternary)
        }
        .frame(width: castPhotoSize, height: castPhotoSize)
        .clipShape(Circle())
    }
}

// MARK: - Where to Watch

/// Services in the user's country, grouped by how the movie is offered.
private struct WhereToWatchSection: View {
    let countryProviders: CountryWatchProviders

    var body: some View {
        VStack(alignment: .leading, spacing: spacingMedium) {
            SectionHeader(title: "Where to Watch")
            ProviderGroup(title: "Stream", providers: countryProviders.flatrate ?? [])
            ProviderGroup(title: "Rent", providers: countryProviders.rent ?? [])
            ProviderGroup(title: "Buy", providers: countryProviders.buy ?? [])
            // The TMDB terms of use require this credit.
            Text("Streaming data from JustWatch")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}

/// One group of services in a row that scrolls sideways. Draws nothing when the group is empty.
private struct ProviderGroup: View {
    let title: LocalizedStringKey
    let providers: [WatchProvider]

    var body: some View {
        if !providers.isEmpty {
            group
        }
    }

    private var group: some View {
        VStack(alignment: .leading, spacing: spacingSmall) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                providerRow
            }
            .scrollClipDisabled()
        }
    }

    private var providerRow: some View {
        HStack(alignment: .top, spacing: spacingMedium) {
            ForEach(providers) { provider in
                ProviderView(provider: provider)
            }
        }
    }
}

private struct ProviderView: View {
    let provider: WatchProvider

    var body: some View {
        VStack(spacing: spacingExtraSmall) {
            AsyncImage(url: logoURL(provider)) { loadedImage in
                loadedImage.resizable().scaledToFill()
            } placeholder: {
                Rectangle().fill(.quaternary)
            }
            .frame(width: providerLogoSize, height: providerLogoSize)
            .clipShape(RoundedRectangle(cornerRadius: providerLogoCornerRadius, style: .continuous))
            Text(provider.providerName)
                .font(.caption2)
                .multilineTextAlignment(.center)
                .lineLimit(providerNameMaxLines)
        }
        .frame(width: providerNameWidth)
    }
}

// MARK: - More Like This

/// Recommended movies. Tapping one opens its details, like `MovieGridItem` in the grid.
private struct MoreLikeThisSection: View {
    let movies: [Movie]

    var body: some View {
        VStack(alignment: .leading, spacing: spacingMedium) {
            SectionHeader(title: "More Like This")
            ScrollView(.horizontal, showsIndicators: false) {
                movieRow
            }
            .scrollClipDisabled()
        }
    }

    private var movieRow: some View {
        HStack(alignment: .top, spacing: spacingLarge) {
            ForEach(movies) { movie in
                recommendationCard(movie)
            }
        }
    }

    /// The parent `NavigationStack` turns the value into a `MovieDetailView`.
    private func recommendationCard(_ movie: Movie) -> some View {
        NavigationLink(value: movie) {
            MovieCardView(movie: movie)
                .frame(width: recommendationCardWidth)
        }
        .buttonStyle(.plain)
    }
}
