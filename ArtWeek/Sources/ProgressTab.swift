import SwiftUI

struct Badge: Identifiable {
    let id: String
    let title: String
    let detail: String
    let symbol: String
    let earned: Bool
}

struct ProgressTab: View {
    @EnvironmentObject var content: ContentStore
    @EnvironmentObject var images: ImageStore
    @EnvironmentObject var progress: ProgressStore

    private var badges: [Badge] {
        let lessons = progress.completedLessons.count
        let seen = progress.seenArtists.count
        return [
            Badge(id: "first-lesson", title: "First lesson", detail: "Finish one lesson", symbol: "book.closed", earned: lessons >= 1),
            Badge(id: "all-lessons", title: "Market graduate", detail: "Finish all \(content.lessons.count) lessons", symbol: "graduationcap", earned: lessons >= content.lessons.count && lessons > 0),
            Badge(id: "streak-3", title: "On a roll", detail: "3-day streak", symbol: "flame", earned: progress.bestStreak >= 3),
            Badge(id: "streak-7", title: "Week of art", detail: "7-day streak", symbol: "flame.fill", earned: progress.bestStreak >= 7),
            Badge(id: "streak-30", title: "Collector's habit", detail: "30-day streak", symbol: "star.circle.fill", earned: progress.bestStreak >= 30),
            Badge(id: "answers-100", title: "Hundred answers", detail: "Answer 100 quiz questions", symbol: "checkmark.seal", earned: progress.quizAnswered >= 100),
            Badge(id: "accuracy", title: "Sharp eye", detail: "80% correct after 50 answers", symbol: "eye", earned: progress.quizAnswered >= 50 && progress.quizCorrect * 100 >= progress.quizAnswered * 80),
            Badge(id: "artists-25", title: "Explorer", detail: "Open 25 artist profiles", symbol: "person.2", earned: seen >= 25),
            Badge(id: "artists-all", title: "Encyclopedia", detail: "Open all \(content.artists.count) artist profiles", symbol: "books.vertical", earned: seen >= content.artists.count && seen > 0),
            Badge(id: "price-10", title: "Specialist", detail: "10 price guesses within 2×", symbol: "dollarsign.circle", earned: progress.priceGoodGuesses >= 10),
            Badge(id: "own-image", title: "Curator", detail: "Add your own image", symbol: "photo.badge.plus", earned: progress.userImagesAdded >= 1),
            Badge(id: "no-mistakes", title: "Clean slate", detail: "Clear your mistakes list after 30 answers", symbol: "sparkles", earned: progress.quizAnswered >= 30 && progress.reviewKeys.isEmpty),
        ]
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        stat("\(progress.streak)", "day streak")
                        stat("\(progress.bestStreak)", "best streak")
                        stat("\(progress.completedLessons.count)/\(content.lessons.count)", "lessons")
                    }
                    HStack {
                        stat("\(progress.quizAnswered)", "answers")
                        stat(progress.quizAnswered == 0 ? "–" : "\(progress.quizCorrect * 100 / progress.quizAnswered)%", "correct")
                        stat("\(progress.seenArtists.count)", "artists seen")
                    }
                }
                Section("Review") {
                    NavigationLink {
                        QuizView(items: QuizEngine(content: content, images: images).review(keys: progress.reviewKeys, count: 10))
                    } label: {
                        Label("Review mistakes (\(progress.reviewKeys.count))", systemImage: "arrow.counterclockwise")
                    }
                    .disabled(progress.reviewKeys.isEmpty)
                    Text("Price guesses: \(progress.priceGoodGuesses) of \(progress.priceGuesses) within 2× of the real result")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                let list = badges
                Section("Badges · \(list.filter(\.earned).count) of \(list.count)") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 12)], spacing: 16) {
                        ForEach(list) { badge in
                            VStack(spacing: 6) {
                                Image(systemName: badge.symbol)
                                    .font(.title)
                                    .foregroundStyle(badge.earned ? Color.orange : Color.secondary.opacity(0.4))
                                    .frame(width: 56, height: 56)
                                    .background(Circle().fill(badge.earned ? Color.orange.opacity(0.15) : Color.secondary.opacity(0.08)))
                                Text(badge.title).font(.caption.weight(.semibold)).multilineTextAlignment(.center)
                                Text(badge.detail).font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
                            }
                            .opacity(badge.earned ? 1 : 0.7)
                        }
                    }
                    .padding(.vertical, 6)
                }
                Section("Settings") {
                    Toggle("Price guesses in mixed quizzes", isOn: $progress.includePricesInQuiz)
                }
            }
            .navigationTitle("Progress")
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(.title2, design: .rounded).weight(.bold)).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
