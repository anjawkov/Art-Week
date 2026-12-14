import Foundation

struct Lesson: Codable, Identifiable, Hashable {
    let id: String
    let chapter: Int
    let number: Int
    let title: String
    let financeTerms: String
    let cards: [String]
    let keyTakeaway: String
    let quizIds: [String]
}

/// A famous work described in text (used for every artist, also when no image may be shown).
struct WorkFact: Codable, Hashable {
    let title: String
    let year: String
    let location: String
}

/// A public-domain image bundled with the app.
struct Artwork: Codable, Hashable, Identifiable {
    let file: String
    let title: String
    let date: String
    let source: String
    let page: String
    var id: String { file }
}

struct Artist: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let lifespan: String
    let nationality: String
    let era: String
    let group: String
    let bio: String
    let career: [String]
    let topWorks: [WorkFact]
    let marketFact: String
    let marketSource: String
    let whyMarketCares: String
    let artworks: [Artwork]
}

struct QuizQuestion: Codable, Identifiable, Hashable {
    let id: String
    let kind: String
    let prompt: String
    let options: [String]
    let answerIndex: Int
    let explanation: String
}

struct NewsSource: Codable, Hashable {
    let name: String
    let feed: String
}

/// A public auction (or reported private) result used in the Price Guess game.
struct PriceRecord: Codable, Identifiable, Hashable {
    let id: String
    let artistId: String
    let work: String
    let made: String
    let sale: String
    let usd: Double
    let note: String
}

struct Fair: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let city: String
    let start: String
    let end: String
    let confirmed: Bool
    let about: String
    let prep: [String]

    private static let parser: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    var startDate: Date { Self.parser.date(from: start) ?? .distantFuture }
    var endDate: Date { Self.parser.date(from: end) ?? .distantFuture }

    /// Whole days from today until the fair opens (0 while it is running).
    func daysUntil(from now: Date = Date()) -> Int {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        return max(0, cal.dateComponents([.day], from: today, to: cal.startOfDay(for: startDate)).day ?? 0)
    }

    func isRunning(at now: Date = Date()) -> Bool {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        return today >= cal.startOfDay(for: startDate) && today <= cal.startOfDay(for: endDate)
    }

    var dateRange: String {
        let out = DateFormatter()
        out.locale = Locale(identifier: "en_US")
        out.dateFormat = "MMM d"
        let year = Calendar.current.component(.year, from: endDate)
        return "\(out.string(from: startDate)) – \(out.string(from: endDate)), \(year)"
    }
}

struct GlossaryEntry: Codable, Identifiable, Hashable {
    let term: String
    let definition: String
    var id: String { term }
}

struct ContentBundle: Codable {
    let lessons: [Lesson]
    let artists: [Artist]
    let quiz: [QuizQuestion]
    let newsSources: [NewsSource]
    let newsKeywords: [String]
    let prices: [PriceRecord]
    let fairs: [Fair]
    let glossary: [GlossaryEntry]
}

extension Artist {
    /// Same artist for everyone on the same calendar day. Shared by the app and the widget.
    static func ofTheDay(in artists: [Artist], date: Date = Date()) -> Artist? {
        guard !artists.isEmpty else { return nil }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        // Stride through the list so consecutive days jump between eras.
        return artists[(day * 37) % artists.count]
    }
}

/// Groups shown in the Artists tab, in display order.
enum ArtistGroup {
    static let order = ["Old Masters", "19th Century", "Modern", "Asian Art", "Surrealism",
                        "Abstract Expressionism", "Contemporary Asia", "Contemporary"]
}
