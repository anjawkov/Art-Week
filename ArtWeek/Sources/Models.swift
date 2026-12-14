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

struct Artwork: Codable, Hashable {
    let title: String
    let year: String
    let location: String
}

struct Artist: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let lifespan: String
    let group: String
    let bio: String
    let career: [String]
    let topWorks: [Artwork]
    let marketFact: String
    let marketSource: String
    let whyMarketCares: String
}

struct QuizQuestion: Codable, Identifiable, Hashable {
    let id: String
    let kind: String
    let prompt: String
    let options: [String]
    let answerIndex: Int
    let explanation: String
}

struct ContentBundle: Codable {
    let lessons: [Lesson]
    let artists: [Artist]
    let quiz: [QuizQuestion]
}
