import SwiftUI

struct QuizHomeView: View {
    @EnvironmentObject var content: ContentStore
    @EnvironmentObject var progress: ProgressStore

    var body: some View {
        NavigationStack {
            List {
                Section {
                    let rate = progress.quizAnswered == 0 ? 0 : progress.quizCorrect * 100 / progress.quizAnswered
                    Text("Correct answers: \(rate)% of \(progress.quizAnswered)")
                }
                Section("Practice") {
                    NavigationLink("Artists and works") {
                        QuizView(questions: Array(content.quiz.filter { $0.kind != "lesson" }.shuffled().prefix(10)))
                    }
                    NavigationLink("Art market") {
                        QuizView(questions: Array(content.quiz.filter { $0.kind == "lesson" }.shuffled().prefix(10)))
                    }
                }
            }
            .navigationTitle("Quiz")
        }
    }
}

struct QuizView: View {
    let questions: [QuizQuestion]
    var onFinish: (() -> Void)? = nil

    @EnvironmentObject var progress: ProgressStore
    @State private var index = 0
    @State private var selected: Int? = nil
    @State private var score = 0
    @State private var finished = false

    var body: some View {
        Group {
            if questions.isEmpty {
                ContentUnavailableView("No questions yet", systemImage: "questionmark.circle")
            } else if finished {
                VStack(spacing: 16) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(.green)
                    Text("\(score) of \(questions.count) correct")
                        .font(.system(.title, design: .serif).weight(.semibold))
                    Text("Done for today. See you tomorrow.")
                        .foregroundStyle(.secondary)
                }
            } else {
                questionView(questions[index])
            }
        }
        .padding()
        .navigationTitle("Quiz")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func questionView(_ q: QuizQuestion) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Question \(index + 1) of \(questions.count)")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(q.prompt)
                .font(.system(.title3, design: .serif).weight(.semibold))
            ForEach(Array(q.options.enumerated()), id: \.offset) { i, option in
                Button {
                    guard selected == nil else { return }
                    selected = i
                    let correct = i == q.answerIndex
                    if correct { score += 1 }
                    progress.record(correct: correct)
                } label: {
                    HStack {
                        Text(option)
                        Spacer()
                        if let selected, i == q.answerIndex {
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
            if selected != nil {
                Text(q.explanation)
                    .foregroundStyle(.secondary)
                Button(index + 1 < questions.count ? "Next" : "Finish") {
                    if index + 1 < questions.count {
                        index += 1
                        selected = nil
                    } else {
                        finished = true
                        onFinish?()
                    }
                }
                .buttonStyle(.borderedProminent)
            }
            Spacer()
        }
    }
}
