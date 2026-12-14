import SwiftUI

struct TodayView: View {
    @EnvironmentObject var content: ContentStore
    @EnvironmentObject var progress: ProgressStore

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Your 10 minutes")
                                .font(.system(.title2, design: .serif).weight(.semibold))
                            Text("Streak: \(progress.streak) day\(progress.streak == 1 ? "" : "s")")
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "flame.fill")
                            .font(.title)
                            .foregroundStyle(.orange)
                    }
                    .padding(.vertical, 4)
                }

                Section("1 · Market Brief") {
                    Text("Headlines from Art Basel, Frieze and the galleries arrive in a later build.")
                        .foregroundStyle(.secondary)
                }

                Section("2 · Artist of the Day") {
                    if let artist = content.artistOfTheDay {
                        NavigationLink(value: artist) {
                            VStack(alignment: .leading) {
                                Text(artist.name).font(.headline)
                                Text(artist.lifespan).foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("3 · Lesson") {
                    if let lesson = progress.nextLesson(content.lessons) {
                        NavigationLink(value: lesson) {
                            VStack(alignment: .leading) {
                                Text(lesson.title).font(.headline)
                                Text("In finance terms: \(lesson.financeTerms)")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } else {
                        Text("All lessons done. New chapters are coming.")
                    }
                }

                Section("4 · Quiz") {
                    NavigationLink("Five quick questions") {
                        QuizView(questions: Array(content.quiz.shuffled().prefix(5)))
                    }
                }
            }
            .navigationTitle("Today")
            .navigationDestination(for: Artist.self) { ArtistDetailView(artist: $0) }
            .navigationDestination(for: Lesson.self) { LessonView(lesson: $0) }
        }
    }
}
