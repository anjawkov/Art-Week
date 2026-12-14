import SwiftUI
import PhotosUI

struct ArtistsView: View {
    @EnvironmentObject var content: ContentStore
    @EnvironmentObject var images: ImageStore
    @State private var search = ""

    private var groups: [(String, [Artist])] {
        let filtered = content.artists.filter {
            search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)
                || $0.era.localizedCaseInsensitiveContains(search)
                || $0.nationality.localizedCaseInsensitiveContains(search)
        }
        let known = ArtistGroup.order.compactMap { g -> (String, [Artist])? in
            let list = filtered.filter { $0.group == g }
            return list.isEmpty ? nil : (g, list)
        }
        let rest = filtered.filter { !ArtistGroup.order.contains($0.group) }
        return rest.isEmpty ? known : known + [("More", rest)]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    ForEach(groups, id: \.0) { group, artists in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(group)
                                .font(.system(.title2, design: .serif).weight(.semibold))
                                .padding(.horizontal)
                            ScrollView(.horizontal, showsIndicators: false) {
                                LazyHStack(spacing: 12) {
                                    ForEach(artists) { artist in
                                        NavigationLink(value: artist) {
                                            ArtistCard(artist: artist)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal)
                            }
                        }
                    }
                }
                .padding(.vertical)
            }
            .searchable(text: $search, prompt: "Artist, era or country")
            .navigationTitle("Artists")
            .navigationDestination(for: Artist.self) { ArtistDetailView(artist: $0) }
        }
    }
}

struct ArtistCard: View {
    let artist: Artist
    @EnvironmentObject var images: ImageStore

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Group {
                if let first = images.images(for: artist).first {
                    ArtImageView(art: first, maxPixel: 400)
                } else {
                    ZStack {
                        Rectangle().fill(.quaternary)
                        Text(initials)
                            .font(.system(.largeTitle, design: .serif).weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(width: 150, height: 180)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            Text(artist.name).font(.subheadline.weight(.semibold)).lineLimit(1)
            Text(artist.lifespan).font(.caption).foregroundStyle(.secondary)
        }
        .frame(width: 150)
    }

    private var initials: String {
        artist.name.split(separator: " ").compactMap(\.first).prefix(2).map(String.init).joined()
    }
}

struct ArtistDetailView: View {
    let artist: Artist
    @EnvironmentObject var images: ImageStore
    @EnvironmentObject var progress: ProgressStore
    @State private var zoomed: ArtImage?
    @State private var pickerItem: PhotosPickerItem?
    @State private var pendingData: Data?
    @State private var newTitle = ""

    private var gallery: [ArtImage] { images.images(for: artist) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let hero = gallery.first {
                    ArtImageView(art: hero, maxPixel: 1200)
                        .frame(height: 340)
                        .frame(maxWidth: .infinity)
                        .clipped()
                        .onTapGesture { zoomed = hero }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(artist.name)
                        .font(.system(.largeTitle, design: .serif).weight(.semibold))
                    Text("\(artist.lifespan) · \(artist.nationality) · \(artist.era)")
                        .foregroundStyle(.secondary)
                    Text(artist.bio).padding(.top, 6)
                }
                .padding(.horizontal)

                galleryRow

                section("Career") {
                    ForEach(artist.career, id: \.self) { step in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Circle().fill(.secondary).frame(width: 6, height: 6)
                            Text(step)
                        }
                    }
                }

                section("Key works") {
                    ForEach(artist.topWorks, id: \.self) { work in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(work.title).font(.headline)
                            Text("\(work.year) · \(work.location)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                section("Market") {
                    Text(artist.marketFact).font(.headline)
                    Text(artist.whyMarketCares)
                    if !artist.marketSource.isEmpty {
                        Text("Source: \(artist.marketSource)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.bottom, 32)
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { progress.markSeen(artist: artist) }
        .fullScreenCover(item: $zoomed) { art in
            ZoomableImageView(art: art)
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    pendingData = data
                    newTitle = ""
                }
                pickerItem = nil
            }
        }
        .alert("Name this work", isPresented: Binding(get: { pendingData != nil }, set: { if !$0 { pendingData = nil } })) {
            TextField("Title", text: $newTitle)
            Button("Save") {
                if let data = pendingData {
                    images.addUserImage(data: data, artistId: artist.id, title: newTitle)
                    progress.noteUserImageAdded()
                }
                pendingData = nil
            }
            Button("Cancel", role: .cancel) { pendingData = nil }
        } message: {
            Text("The image stays on this iPhone and appears in the quiz.")
        }
    }

    private var galleryRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Works").font(.system(.title3, design: .serif).weight(.semibold))
                Spacer()
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label("Add image", systemImage: "plus")
                }
            }
            .padding(.horizontal)
            if gallery.isEmpty {
                Text("Works by \(artist.name) are protected by copyright, so the app shows no pictures here. Add your own photos, for example from a fair or a museum visit.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(gallery) { art in
                            VStack(alignment: .leading, spacing: 4) {
                                ArtImageView(art: art, maxPixel: 500)
                                    .frame(width: 200, height: 220)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                    .onTapGesture { zoomed = art }
                                    .contextMenu {
                                        if art.isUserImage {
                                            Button("Delete", role: .destructive) { images.deleteUserImage(art) }
                                        }
                                    }
                                Text(art.title).font(.caption.weight(.semibold)).lineLimit(2)
                                Text(art.caption).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                            }
                            .frame(width: 200)
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(.title3, design: .serif).weight(.semibold))
            content()
        }
        .padding(.horizontal)
    }
}

/// Full-screen image with pinch to zoom, double tap and a caption.
struct ZoomableImageView: View {
    let art: ArtImage
    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            ArtImageView(art: art, maxPixel: 2200, contentMode: .fit)
                .scaleEffect(scale)
                .offset(offset)
                .gesture(
                    MagnifyGesture()
                        .onChanged { scale = max(1, lastScale * $0.magnification) }
                        .onEnded { _ in lastScale = scale; if scale == 1 { offset = .zero; lastOffset = .zero } }
                        .simultaneously(with: DragGesture()
                            .onChanged { v in
                                guard scale > 1 else { return }
                                offset = CGSize(width: lastOffset.width + v.translation.width,
                                                height: lastOffset.height + v.translation.height)
                            }
                            .onEnded { _ in lastOffset = offset })
                )
                .onTapGesture(count: 2) {
                    withAnimation {
                        if scale > 1 { scale = 1; lastScale = 1; offset = .zero; lastOffset = .zero }
                        else { scale = 2.5; lastScale = 2.5 }
                    }
                }
            Button { dismiss() } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.white)
                    .padding()
            }
            VStack {
                Spacer()
                VStack(alignment: .leading, spacing: 2) {
                    Text(art.title).font(.headline)
                    Text(art.caption).font(.caption)
                }
                .foregroundStyle(.white)
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.black.opacity(0.5))
            }
        }
    }
}
