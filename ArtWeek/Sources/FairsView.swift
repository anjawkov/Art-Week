import SwiftUI

struct FairsView: View {
    @EnvironmentObject var content: ContentStore

    var body: some View {
        List {
            ForEach(content.upcomingFairs) { fair in
                NavigationLink {
                    FairDetailView(fair: fair)
                } label: {
                    FairRow(fair: fair)
                }
            }
            Section {
                Text("Dates marked 'expected' are not yet announced by the organiser.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Fair calendar")
    }
}

struct FairRow: View {
    let fair: Fair

    var body: some View {
        HStack(spacing: 14) {
            VStack {
                if fair.isRunning() {
                    Text("NOW").font(.caption.weight(.bold)).foregroundStyle(.green)
                } else {
                    Text("\(fair.daysUntil())").font(.system(.title2, design: .rounded).weight(.bold)).monospacedDigit()
                    Text("days").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(width: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text(fair.name).font(.headline)
                Text("\(fair.city) · \(fair.dateRange)\(fair.confirmed ? "" : " (expected)")")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

struct FairDetailView: View {
    let fair: Fair

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(fair.name).font(.system(.title, design: .serif).weight(.semibold))
                    Text("\(fair.city) · \(fair.dateRange)\(fair.confirmed ? "" : " (expected)")")
                        .foregroundStyle(.secondary)
                    if fair.isRunning() {
                        Label("The fair is on now", systemImage: "dot.radiowaves.left.and.right")
                            .foregroundStyle(.green)
                    } else {
                        Label("\(fair.daysUntil()) days to go", systemImage: "calendar")
                    }
                    Text(fair.about).padding(.top, 4)
                }
                .padding(.vertical, 4)
            }
            Section("How to prepare") {
                ForEach(fair.prep, id: \.self) { tip in
                    Label(tip, systemImage: "checkmark.circle")
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct GlossaryView: View {
    @EnvironmentObject var content: ContentStore
    @State private var search = ""

    private var entries: [GlossaryEntry] {
        guard !search.isEmpty else { return content.glossary }
        return content.glossary.filter {
            $0.term.localizedCaseInsensitiveContains(search) || $0.definition.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        List(entries) { entry in
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.term).font(.headline)
                Text(entry.definition).foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
        }
        .searchable(text: $search, prompt: "Search terms")
        .navigationTitle("Glossary")
    }
}
