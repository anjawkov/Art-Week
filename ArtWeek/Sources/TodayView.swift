import SwiftUI

struct TodayView: View {
    @EnvironmentObject var content: ContentStore
    @EnvironmentObject var images: ImageStore
    @EnvironmentObject var progress: ProgressStore
    @EnvironmentObject var news: NewsStore
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header
                    nextFair
                    marketBrief
                    artistOfTheDay
                    lesson
                    quiz
                }
                .padding()
            }
            .navigationTitle("Today")
            .navigationDestination(for: Artist.self) { ArtistDetailView(artist: $0) }
            .navigationDestination(for: Lesson.self) { LessonView(lesson: $0) }
            .task { await news.refreshIfNeeded(sources: content.newsSources, keywords: content.newsKeywords) }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Your 10 minutes")
                    .font(.system(.title2, design: .serif).weight(.semibold))
                Text("Streak: \(progress.streak) day\(progress.streak == 1 ? "" : "s") · \(progress.completedLessons.count) of \(content.lessons.count) lessons")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "flame.fill").font(.title).foregroundStyle(.orange)
        }
    }

    @ViewBuilder
    private var nextFair: some View {
        if let fair = content.upcomingFairs.first {
            NavigationLink {
                FairDetailView(fair: fair)
            } label: {
                FairRow(fair: fair)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
        }
    }

    private func stepTitle(_ number: Int, _ title: String, minutes: Int) -> some View {
        HStack {
            Text("\(number) · \(title)").font(.system(.title3, design: .serif).weight(.semibold))
            Spacer()
            Text("\(minutes) min").font(.caption).foregroundStyle(.secondary)
        }
    }

    private var marketBrief: some View {
        VStack(alignment: .leading, spacing: 10) {
            stepTitle(1, "Market Brief", minutes: 2)
            if news.items.isEmpty {
                Text(news.isLoading ? "Loading headlines…" : (news.lastError ?? "No headlines right now."))
                    .foregroundStyle(.secondary)
            }
            ForEach(news.items.prefix(4)) { item in
                Button { openURL(item.link) } label: { NewsRow(item: item) }
                    .buttonStyle(.plain)
                Divider()
            }
            NavigationLink("All headlines") { NewsListView() }
        }
    }

    @ViewBuilder
    private var artistOfTheDay: some View {
        if let artist = content.artistOfTheDay {
            VStack(alignment: .leading, spacing: 10) {
                stepTitle(2, "Artist of the Day", minutes: 2)
                NavigationLink(value: artist) {
                    VStack(alignment: .leading, spacing: 8) {
                        if let hero = images.images(for: artist).first {
                            ArtImageView(art: hero, maxPixel: 1000)
                                .frame(height: 240)
                                .frame(maxWidth: .infinity)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        Text(artist.name).font(.system(.title2, design: .serif).weight(.semibold))
                        Text("\(artist.lifespan) · \(artist.era)").foregroundStyle(.secondary)
                        Text(artist.bio).lineLimit(3)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var lesson: some View {
        VStack(alignment: .leading, spacing: 10) {
            stepTitle(3, "Lesson", minutes: 3)
            if let lesson = progress.nextLesson(content.lessons) {
                NavigationLink(value: lesson) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Lesson \(lesson.number): \(lesson.title)").font(.headline)
                        Text("In finance terms: \(lesson.financeTerms)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            } else {
                Text("All lessons done. Review them in the Learn tab.")
            }
        }
    }

    private var quiz: some View {
        VStack(alignment: .leading, spacing: 10) {
            stepTitle(4, "Quiz", minutes: 3)
            NavigationLink {
                QuizView(items: QuizEngine(content: content, images: images)
                    .make(mode: .mixed, count: 5, includePrices: progress.includePricesInQuiz))
            } label: {
                Label("Five questions, mostly pictures", systemImage: "photo.on.rectangle.angled")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
        }
    }
}
