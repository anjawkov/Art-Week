import Foundation

/// One quiz item. Picture questions are generated from the artworks, so the pool
/// grows with every image (including the user's own).
struct QuizItem: Identifiable {
    enum Kind {
        case text(QuizQuestion)
        /// Show one image, pick the artist.
        case imageToArtist(image: ArtImage, options: [String], answer: Int)
        /// Show an artist's name, pick which of four images is theirs.
        case artistToImage(artist: String, images: [ArtImage], answer: Int)
        /// Show one image, pick the era or movement.
        case imageToEra(image: ArtImage, options: [String], answer: Int)
        /// Four images, three by one artist: find the odd one out.
        case oddOneOut(images: [ArtImage], answer: Int, artist: String)
        /// Estimate an auction price.
        case priceGuess(record: PriceRecord, artist: Artist, image: ArtImage?)
    }

    let id = UUID()
    let kind: Kind
    let explanation: String
    /// Identifies the question for the "review mistakes" list.
    var reviewKey: String? = nil
}

enum QuizMode: String, CaseIterable, Identifiable {
    case mixed = "Mixed"
    case pictures = "Pictures"
    case market = "Art market"
    case prices = "Price Guess"
    case review = "Review mistakes"
    var id: String { rawValue }
}

struct QuizEngine {
    let content: ContentStore
    let images: ImageStore

    private struct Entry {
        let image: ArtImage
        let artist: Artist
    }

    private var pool: [Entry] {
        content.artists.flatMap { artist in
            images.images(for: artist).map { Entry(image: $0, artist: artist) }
        }
    }

    func make(mode: QuizMode, count: Int, includePrices: Bool = true) -> [QuizItem] {
        if mode == .prices {
            return content.prices.shuffled().prefix(count).compactMap(priceItem)
        }
        if mode == .review {
            return []
        }
        var items: [QuizItem] = []
        let text = (mode == .market ? content.quiz.filter { $0.kind == "lesson" } : content.quiz).shuffled()
        var textIndex = 0
        for i in 0..<count {
            let wantText: Bool
            switch mode {
            case .market: wantText = true
            case .pictures: wantText = false
            case .mixed: wantText = i % 3 == 2
            case .prices, .review: wantText = false
            }
            if mode == .mixed, includePrices, i % 5 == 4, let record = content.prices.randomElement(),
               let item = priceItem(record) {
                items.append(item)
            } else if wantText, textIndex < text.count {
                let q = text[textIndex]
                textIndex += 1
                items.append(textItem(q))
            } else if let item = pictureQuestion() {
                items.append(item)
            } else if textIndex < text.count {
                let q = text[textIndex]
                textIndex += 1
                items.append(textItem(q))
            }
        }
        return items
    }

    func textItem(_ q: QuizQuestion) -> QuizItem {
        QuizItem(kind: .text(q), explanation: q.explanation, reviewKey: "text:\(q.id)")
    }

    func priceItem(_ record: PriceRecord) -> QuizItem? {
        guard let artist = content.artist(id: record.artistId) else { return nil }
        let image = images.images(for: artist).first { $0.title.lowercased() == record.work.lowercased() }
            ?? images.images(for: artist).first
        return QuizItem(kind: .priceGuess(record: record, artist: artist, image: image), explanation: record.note)
    }

    /// Rebuilds questions the user got wrong before.
    func review(keys: [String], count: Int) -> [QuizItem] {
        let entries = pool
        var items: [QuizItem] = []
        for key in keys.shuffled() {
            if key.hasPrefix("text:"), let q = content.quiz.first(where: { "text:\($0.id)" == key }) {
                items.append(textItem(q))
            } else if key.hasPrefix("img:"), let e = entries.first(where: { "img:\($0.image.id)" == key }) {
                items.append(imageToArtist(for: e))
            }
            if items.count == count { break }
        }
        return items
    }

    func pictureQuestion() -> QuizItem? {
        let entries = pool
        guard entries.count >= 4 else { return nil }
        switch Int.random(in: 0..<10) {
        case 0...3: return imageToArtist(entries)
        case 4...6: return artistToImage(entries)
        case 7...8: return imageToEra(entries)
        default: return oddOneOut(entries) ?? imageToArtist(entries)
        }
    }

    /// Distractor artists, preferring the same era so the question is fair but not trivial.
    private func distractors(for artist: Artist, count: Int) -> [Artist] {
        let others = content.artists.filter { $0.id != artist.id }
        let sameEra = others.filter { $0.era == artist.era || $0.group == artist.group }.shuffled()
        let rest = others.filter { !sameEra.contains($0) }.shuffled()
        return Array((sameEra.prefix(2) + rest).prefix(count))
    }

    private func imageToArtist(_ entries: [Entry]) -> QuizItem? {
        guard let e = entries.randomElement() else { return nil }
        return imageToArtist(for: e)
    }

    private func imageToArtist(for e: Entry) -> QuizItem {
        var names = distractors(for: e.artist, count: 3).map(\.name) + [e.artist.name]
        names.shuffle()
        let answer = names.firstIndex(of: e.artist.name) ?? 0
        return QuizItem(kind: .imageToArtist(image: e.image, options: names, answer: answer),
                        explanation: "\(e.image.title) is by \(e.artist.name) (\(e.artist.era)).",
                        reviewKey: "img:\(e.image.id)")
    }

    private func artistToImage(_ entries: [Entry]) -> QuizItem? {
        guard let e = entries.randomElement() else { return nil }
        let wrongArtists = Set(distractors(for: e.artist, count: 3).map(\.id))
        var wrong: [ArtImage] = []
        for id in wrongArtists {
            if let img = entries.filter({ $0.artist.id == id }).randomElement()?.image { wrong.append(img) }
        }
        if wrong.count < 3 {
            wrong += entries.filter { $0.artist.id != e.artist.id && !wrong.contains($0.image) }
                .shuffled().prefix(3 - wrong.count).map(\.image)
        }
        var all = wrong + [e.image]
        all.shuffle()
        let answer = all.firstIndex(of: e.image) ?? 0
        return QuizItem(kind: .artistToImage(artist: e.artist.name, images: all, answer: answer),
                        explanation: "\(e.artist.name) painted \(e.image.title).")
    }

    private func imageToEra(_ entries: [Entry]) -> QuizItem? {
        guard let e = entries.randomElement() else { return nil }
        let eras = Array(Set(content.artists.map(\.era)).subtracting([e.artist.era])).shuffled().prefix(3)
        guard eras.count == 3 else { return imageToArtist(entries) }
        var options = Array(eras) + [e.artist.era]
        options.shuffle()
        let answer = options.firstIndex(of: e.artist.era) ?? 0
        return QuizItem(kind: .imageToEra(image: e.image, options: options, answer: answer),
                        explanation: "\(e.image.title) by \(e.artist.name) belongs to \(e.artist.era).")
    }

    private func oddOneOut(_ entries: [Entry]) -> QuizItem? {
        let byArtist = Dictionary(grouping: entries, by: { $0.artist.id }).filter { $0.value.count >= 3 }
        guard let picked = byArtist.randomElement(), let artist = picked.value.first?.artist else { return nil }
        let group = picked.value
        let three = group.shuffled().prefix(3).map(\.image)
        guard let odd = entries.filter({ $0.artist.era != artist.era && $0.artist.id != artist.id }).randomElement()
                ?? entries.filter({ $0.artist.id != artist.id }).randomElement() else { return nil }
        var all = three + [odd.image]
        all.shuffle()
        let answer = all.firstIndex(of: odd.image) ?? 0
        return QuizItem(kind: .oddOneOut(images: all, answer: answer, artist: artist.name),
                        explanation: "Three works are by \(artist.name). The odd one is \(odd.image.title) by \(odd.artist.name).")
    }
}
