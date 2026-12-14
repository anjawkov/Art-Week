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
                    ForEach(QuizMode.allCases) { mode in
                        NavigationLink {
                            QuizView(items: QuizEngine(content: content, images: images).make(mode: mode, count: 10))
                        } label: {
                            Label(mode.rawValue, systemImage: icon(mode))
                        }
                    }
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
