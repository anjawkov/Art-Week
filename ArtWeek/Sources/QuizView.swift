import SwiftUI

struct QuizHomeView: View {
    @EnvironmentObject var content: ContentStore
    @EnvironmentObject var images: ImageStore
    @EnvironmentObject var progress: ProgressStore

    var body: some View {
        NavigationStack {
            List {
                Section {
                    let rate = progress.quizAnswered == 0 ? 0 : progress.quizCorrect * 100 / progress.quizAnswered
                    HStack {
                        VStack(alignment: .leading) {
                            Text("\(rate)%").font(.system(.largeTitle, design: .serif).weight(.semibold))
                            Text("correct of \(progress.quizAnswered) answers").foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "photo.stack").font(.largeTitle).foregroundStyle(.secondary)
                    }
                }
                Section("Practice") {
                    ForEach([QuizMode.mixed, .pictures, .market, .prices]) { mode in
                        NavigationLink {
                            QuizView(items: QuizEngine(content: content, images: images)
                                .make(mode: mode, count: 10, includePrices: progress.includePricesInQuiz))
                        } label: {
                            Label(mode.rawValue, systemImage: icon(mode))
                        }
                    }
                    let mistakes = progress.reviewKeys.count
                    NavigationLink {
                        QuizView(items: QuizEngine(content: content, images: images)
                            .review(keys: progress.reviewKeys, count: 10))
                    } label: {
                        Label("Review mistakes (\(mistakes))", systemImage: icon(.review))
                    }
                    .disabled(mistakes == 0)
                }
                Section {
                    Toggle("Price guesses in mixed quizzes", isOn: $progress.includePricesInQuiz)
                } footer: {
                    Text("The Price Guess mode is always available on its own.")
                }
                Section {
                    Text("Picture questions are drawn from \(content.artists.reduce(0) { $0 + images.images(for: $1).count }) images, including the ones you added.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Quiz")
        }
    }

    private func icon(_ mode: QuizMode) -> String {
        switch mode {
        case .mixed: return "shuffle"
        case .pictures: return "photo.on.rectangle"
        case .market: return "chart.line.uptrend.xyaxis"
        case .prices: return "dollarsign.circle"
        case .review: return "arrow.counterclockwise"
        }
    }
}

struct QuizView: View {
    /// Kept in state so a re-render of the parent does not reshuffle a running quiz.
    @State private var items: [QuizItem]
    var onFinish: (() -> Void)? = nil

    init(items: [QuizItem], onFinish: (() -> Void)? = nil) {
        _items = State(initialValue: items)
        self.onFinish = onFinish
    }

    @EnvironmentObject var progress: ProgressStore
    @State private var index = 0
    @State private var selected: Int? = nil
    @State private var score = 0
    @State private var finished = false
    @State private var zoomed: ArtImage? = nil

    var body: some View {
        Group {
            if items.isEmpty {
                ContentUnavailableView("No questions yet", systemImage: "questionmark.circle")
            } else if finished {
                VStack(spacing: 16) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(.green)
                    Text("\(score) of \(items.count) correct")
                        .font(.system(.title, design: .serif).weight(.semibold))
                    Text("Well done. See you tomorrow.")
                        .foregroundStyle(.secondary)
                }
            } else {
                ScrollView {
                    questionView(items[index])
                        .padding()
                }
            }
        }
        .navigationTitle("Quiz")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $zoomed) { art in
            ZoomableImageView(art: art)
        }
    }

    @ViewBuilder
    private func questionView(_ item: QuizItem) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Question \(index + 1) of \(items.count)")
                .font(.caption)
                .foregroundStyle(.secondary)
            switch item.kind {
            case .text(let q):
                prompt(q.prompt)
                textOptions(q.options, answer: q.answerIndex)
            case .imageToArtist(let image, let options, let answer):
                prompt("Who made this work?")
                bigImage(image)
                textOptions(options, answer: answer)
            case .imageToEra(let image, let options, let answer):
                prompt("Which era or movement is this?")
                bigImage(image)
                textOptions(options, answer: answer)
            case .artistToImage(let artist, let images, let answer):
                prompt("Which work is by \(artist)?")
                imageGrid(images, answer: answer)
            case .oddOneOut(let images, let answer, _):
                prompt("Three of these are by the same artist. Which one is not?")
                imageGrid(images, answer: answer)
            case .priceGuess(let record, let artist, let image):
                PriceGuessView(record: record, artist: artist, image: image, onZoom: { zoomed = $0 }) { good in
                    guard selected == nil else { return }
                    selected = good ? 1 : 0
                    if good { score += 1 }
                    progress.recordPriceGuess(good: good)
                }
                .id(item.id)
            }
            if selected != nil {
                Text(item.explanation)
                    .foregroundStyle(.secondary)
                Button(index + 1 < items.count ? "Next" : "Finish") {
                    if index + 1 < items.count {
                        index += 1
                        selected = nil
                    } else {
                        finished = true
                        onFinish?()
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private func prompt(_ text: String) -> some View {
        Text(text).font(.system(.title3, design: .serif).weight(.semibold))
    }

    private func bigImage(_ image: ArtImage) -> some View {
        ArtImageView(art: image, maxPixel: 1100, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .frame(height: 300)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .onTapGesture { zoomed = image }
    }

    private func choose(_ i: Int, answer: Int) {
        guard selected == nil else { return }
        selected = i
        let correct = i == answer
        if correct { score += 1 }
        progress.record(correct: correct)
        progress.noteAnswer(key: items[index].reviewKey, correct: correct)
    }

    private func textOptions(_ options: [String], answer: Int) -> some View {
        ForEach(Array(options.enumerated()), id: \.offset) { i, option in
            Button {
                choose(i, answer: answer)
            } label: {
                HStack {
                    Text(option).multilineTextAlignment(.leading)
                    Spacer()
                    if selected != nil, i == answer {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    } else if selected == i {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
                    }
                }
                .padding()
                .frame(maxWidth: .infinity)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
        }
    }

    private func imageGrid(_ images: [ArtImage], answer: Int) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(Array(images.enumerated()), id: \.offset) { i, image in
                Button {
                    if selected == nil { choose(i, answer: answer) } else { zoomed = image }
                } label: {
                    ArtImageView(art: image, maxPixel: 500)
                        .frame(height: 170)
                        .frame(maxWidth: .infinity)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay {
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(borderColor(i, answer: answer), lineWidth: 4)
                        }
                        .overlay(alignment: .bottomLeading) {
                            if selected != nil {
                                Text(image.title)
                                    .font(.caption2)
                                    .lineLimit(2)
                                    .padding(6)
                                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 6))
                                    .padding(6)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func borderColor(_ i: Int, answer: Int) -> Color {
        guard let selected else { return .clear }
        if i == answer { return .green }
        if i == selected { return .red }
        return .clear
    }
}


/// Estimate an auction price on a logarithmic slider, then see the real result.
struct PriceGuessView: View {
    let record: PriceRecord
    let artist: Artist
    let image: ArtImage?
    var onZoom: (ArtImage) -> Void
    var onDone: (Bool) -> Void

    // log10 of the price in USD: 5 = $100,000, 9 = $1 billion
    @State private var logGuess: Double = 7
    @State private var revealed = false

    private var guess: Double { pow(10, logGuess) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Guess the price")
                .font(.system(.title3, design: .serif).weight(.semibold))
            if let image {
                ArtImageView(art: image, maxPixel: 1000, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .frame(height: 240)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .onTapGesture { onZoom(image) }
                if image.title.lowercased() != record.work.lowercased() {
                    Text("Picture: another work by \(artist.name)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(record.work).font(.headline)
                Text("\(artist.name) · \(record.made)")
                Text(record.sale).foregroundStyle(.secondary)
            }
            VStack(spacing: 6) {
                Text(Self.format(guess))
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .monospacedDigit()
                Slider(value: $logGuess, in: 5...8.7)
                    .disabled(revealed)
                HStack {
                    Text("$100k").font(.caption2)
                    Spacer()
                    Text("$500m").font(.caption2)
                }
                .foregroundStyle(.secondary)
            }
            if !revealed {
                Button("Lock in my guess") {
                    revealed = true
                    onDone(ratio <= 2)
                }
                .buttonStyle(.borderedProminent)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Actual: \(Self.format(record.usd))")
                        .font(.title2.weight(.semibold))
                    Text(verdict)
                        .font(.headline)
                        .foregroundStyle(ratio <= 2 ? .green : (ratio <= 4 ? .orange : .red))
                    Text(String(format: "Your guess was %.1f× %@ the result.", ratio, guess >= record.usd ? "above" : "below"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var ratio: Double { max(guess, record.usd) / min(guess, record.usd) }

    private var verdict: String {
        switch ratio {
        case ..<1.5: return "Excellent, auction-house specialist level"
        case ..<2: return "Close"
        case ..<4: return "Right ballpark"
        default: return "Way off"
        }
    }

    static func format(_ usd: Double) -> String {
        if usd >= 1_000_000_000 { return String(format: "$%.2fbn", usd / 1_000_000_000) }
        if usd >= 1_000_000 { return String(format: usd >= 10_000_000 ? "$%.0fm" : "$%.1fm", usd / 1_000_000) }
        return String(format: "$%.0fk", usd / 1_000)
    }
}
