import SwiftUI

struct LearnView: View {
    @EnvironmentObject var content: ContentStore
    @EnvironmentObject var progress: ProgressStore

    private let chapterNames = [1: "How the market works", 2: "What drives value", 3: "Art as an asset"]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink { FairsView() } label: {
                        Label("Fair calendar", systemImage: "calendar")
                    }
                    NavigationLink { GlossaryView() } label: {
                        Label("Glossary", systemImage: "character.book.closed")
                    }
                }
                ForEach(chapterNames.keys.sorted(), id: \.self) { chapter in
                    let lessons = content.lessons.filter { $0.chapter == chapter }
                    if !lessons.isEmpty {
                        Section("Chapter \(chapter) · \(chapterNames[chapter] ?? "")") {
                            ForEach(lessons) { lesson in
                                NavigationLink(value: lesson) {
                                    HStack {
                                        Text("\(lesson.number). \(lesson.title)")
                                        Spacer()
                                        if progress.completedLessons.contains(lesson.id) {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(.green)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Learn")
            .navigationDestination(for: Lesson.self) { LessonView(lesson: $0) }
        }
    }
}

struct LessonView: View {
    let lesson: Lesson
    @EnvironmentObject var content: ContentStore
    @EnvironmentObject var progress: ProgressStore
    @State private var page = 0

    var body: some View {
        VStack {
            TabView(selection: $page) {
                ForEach(Array(lesson.cards.enumerated()), id: \.offset) { index, card in
                    LessonCard(text: card)
                        .tag(index)
                }
                VStack(alignment: .leading, spacing: 16) {
                    Text("In finance terms")
                        .font(.caption.weight(.semibold))
                        .textCase(.uppercase)
                        .foregroundStyle(.secondary)
                    Text(lesson.financeTerms)
                        .font(.system(.title3, design: .serif))
                    Divider()
                    Text("Key takeaway")
                        .font(.caption.weight(.semibold))
                        .textCase(.uppercase)
                        .foregroundStyle(.secondary)
                    Text(lesson.keyTakeaway)
                        .font(.body.weight(.medium))
                    NavigationLink("Check yourself") {
                        QuizView(items: content.questions(ids: lesson.quizIds).map {
                            QuizItem(kind: .text($0), explanation: $0.explanation)
                        }) {
                            progress.complete(lesson: lesson)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.top)
                }
                .padding(24)
                .tag(lesson.cards.count)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
        }
        .navigationTitle(lesson.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct LessonCard: View {
    let text: String
    var body: some View {
        ScrollView {
            Text(text)
                .font(.system(.title3, design: .serif))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
        }
    }
}
