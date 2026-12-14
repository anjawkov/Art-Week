import SwiftUI

struct ArtistsView: View {
    @EnvironmentObject var content: ContentStore

    var body: some View {
        NavigationStack {
            List {
                ForEach(["Classic and Modern", "Postwar and Contemporary"], id: \.self) { group in
                    let artists = content.artists.filter { $0.group == group }
                    if !artists.isEmpty {
                        Section(group) {
                            ForEach(artists) { artist in
                                NavigationLink(value: artist) {
                                    VStack(alignment: .leading) {
                                        Text(artist.name)
                                        Text(artist.lifespan).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Artists")
            .navigationDestination(for: Artist.self) { ArtistDetailView(artist: $0) }
        }
    }
}

struct ArtistDetailView: View {
    let artist: Artist

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(artist.name)
                        .font(.system(.largeTitle, design: .serif).weight(.semibold))
                    Text(artist.lifespan).foregroundStyle(.secondary)
                    Text(artist.bio).padding(.top, 4)
                }
                .padding(.vertical, 4)
            }
            Section("Career") {
                ForEach(artist.career, id: \.self) { step in
                    Label(step, systemImage: "circle.fill")
                        .labelStyle(TimelineLabelStyle())
                }
            }
            Section("Top works") {
                ForEach(artist.topWorks, id: \.self) { work in
                    VStack(alignment: .leading) {
                        Text(work.title).font(.headline)
                        Text("\(work.year) · \(work.location)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Section("Market") {
                Text(artist.marketFact).font(.headline)
                Text(artist.whyMarketCares)
                Text("Source: \(artist.marketSource)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct TimelineLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            configuration.icon
                .font(.system(size: 6))
                .foregroundStyle(.secondary)
            configuration.title
        }
    }
}
