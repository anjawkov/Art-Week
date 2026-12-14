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

struct ContentBundle: Codable {
    let lessons: [Lesson]
    let artists: [Artist]
    let quiz: [QuizQuestion]
    let newsSources: [NewsSource]
    let newsKeywords: [String]
}

/// Groups shown in the Artists tab, in display order.
enum ArtistGroup {
    static let order = ["Old Masters", "19th Century", "Modern", "Asian Art", "Surrealism",
                        "Abstract Expressionism", "Contemporary Asia", "Contemporary"]
}
