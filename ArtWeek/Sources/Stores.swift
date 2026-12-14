import Foundation
import SwiftUI

final class ContentStore: ObservableObject {
    @Published private(set) var lessons: [Lesson] = []
    @Published private(set) var artists: [Artist] = []
    @Published private(set) var quiz: [QuizQuestion] = []
    @Published private(set) var newsSources: [NewsSource] = []
    @Published private(set) var newsKeywords: [String] = []
    @Published private(set) var prices: [PriceRecord] = []
    @Published private(set) var fairs: [Fair] = []
    @Published private(set) var glossary: [GlossaryEntry] = []

    init() {
        guard let url = Bundle.main.url(forResource: "content", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return }
        do {
            let bundle = try JSONDecoder().decode(ContentBundle.self, from: data)
            lessons = bundle.lessons.sorted { $0.number < $1.number }
            artists = bundle.artists
            quiz = bundle.quiz
            newsSources = bundle.newsSources
            newsKeywords = bundle.newsKeywords
            prices = bundle.prices
            fairs = bundle.fairs.sorted { $0.start < $1.start }
            glossary = bundle.glossary
        } catch {
            print("content.json could not be decoded: \(error)")
        }
    }

    func artist(id: String) -> Artist? { artists.first { $0.id == id } }

    /// Same artist for everyone on the same calendar day, rotating through the list.
    var artistOfTheDay: Artist? { Artist.ofTheDay(in: artists) }

    /// Fairs that have not ended yet, soonest first.
    var upcomingFairs: [Fair] {
        let today = Calendar.current.startOfDay(for: Date())
        return fairs.filter { Calendar.current.startOfDay(for: $0.endDate) >= today }
    }

    func questions(ids: [String]) -> [QuizQuestion] {
        ids.compactMap { id in quiz.first { $0.id == id } }
    }
}

final class ProgressStore: ObservableObject {
    @AppStorage("completedLessons") private var completedRaw: String = ""
    @AppStorage("streak") var streak: Int = 0
    @AppStorage("lastActiveDay") private var lastActiveDay: String = ""
    @AppStorage("quizCorrect") var quizCorrect: Int = 0
    @AppStorage("quizAnswered") var quizAnswered: Int = 0
    @AppStorage("seenArtists") private var seenRaw: String = ""
    @AppStorage("reviewKeys") private var reviewRaw: String = ""
    @AppStorage("priceGuesses") var priceGuesses: Int = 0
    @AppStorage("priceGoodGuesses") var priceGoodGuesses: Int = 0
    @AppStorage("includePricesInQuiz") var includePricesInQuiz: Bool = true {
        willSet { objectWillChange.send() }
    }
    @AppStorage("bestStreak") var bestStreak: Int = 0
    @AppStorage("userImagesAdded") var userImagesAdded: Int = 0

    /// Questions answered wrongly, to be repeated in Review mode ("text:<id>" or "img:<image id>").
    var reviewKeys: [String] {
        reviewRaw.split(separator: "|").map(String.init)
    }

    func noteAnswer(key: String?, correct: Bool) {
        guard let key else { return }
        var keys = reviewKeys
        if correct {
            keys.removeAll { $0 == key }
        } else if !keys.contains(key) {
            keys.append(key)
            if keys.count > 200 { keys.removeFirst(keys.count - 200) }
        }
        reviewRaw = keys.joined(separator: "|")
        objectWillChange.send()
    }

    func recordPriceGuess(good: Bool) {
        priceGuesses += 1
        if good { priceGoodGuesses += 1 }
        markActiveToday()
        objectWillChange.send()
    }

    func noteUserImageAdded() {
        userImagesAdded += 1
        objectWillChange.send()
    }

    var completedLessons: Set<String> {
        Set(completedRaw.split(separator: ",").map(String.init))
    }

    var seenArtists: Set<String> {
        Set(seenRaw.split(separator: ",").map(String.init))
    }

    func nextLesson(_ lessons: [Lesson]) -> Lesson? {
        let done = completedLessons
        return lessons.first { !done.contains($0.id) }
    }

    func complete(lesson: Lesson) {
        var set = completedLessons
        set.insert(lesson.id)
        completedRaw = set.sorted().joined(separator: ",")
        markActiveToday()
        objectWillChange.send()
    }

    func markSeen(artist: Artist) {
        var set = seenArtists
        guard !set.contains(artist.id) else { return }
        set.insert(artist.id)
        seenRaw = set.sorted().joined(separator: ",")
        objectWillChange.send()
    }

    func record(correct: Bool) {
        quizAnswered += 1
        if correct { quizCorrect += 1 }
        markActiveToday()
        objectWillChange.send()
    }

    private func markActiveToday() {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let today = formatter.string(from: Date())
        guard lastActiveDay != today else { return }
        let yesterday = formatter.string(from: Calendar.current.date(byAdding: .day, value: -1, to: Date())!)
        streak = (lastActiveDay == yesterday) ? streak + 1 : 1
        bestStreak = max(bestStreak, streak)
        lastActiveDay = today
    }
}
