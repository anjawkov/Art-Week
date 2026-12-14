import SwiftUI

struct NewsItem: Identifiable, Hashable {
    let id: String
    let title: String
    let summary: String
    let link: URL
    let source: String
    let date: Date?
}

/// Loads the RSS feeds and keeps only stories about fairs, galleries, auctions and artists.
@MainActor
final class NewsStore: ObservableObject {
    @Published private(set) var items: [NewsItem] = []
    @Published private(set) var isLoading = false
    @Published private(set) var lastError: String?
    private var loadedAt: Date?

    func refreshIfNeeded(sources: [NewsSource], keywords: [String]) async {
        if let loadedAt, Date().timeIntervalSince(loadedAt) < 30 * 60, !items.isEmpty { return }
        await refresh(sources: sources, keywords: keywords)
    }

    func refresh(sources: [NewsSource], keywords: [String]) async {
        isLoading = true
        lastError = nil
        var all: [NewsItem] = []
        await withTaskGroup(of: [NewsItem].self) { group in
            for source in sources {
                group.addTask { await Self.fetch(source) }
            }
            for await list in group { all += list }
        }
        let lowered = keywords.map { $0.lowercased() }
        let matching = all.filter { item in
            let text = (item.title + " " + item.summary).lowercased()
            return lowered.contains { text.contains($0) }
        }
        let chosen = matching.isEmpty ? all : matching
        var seen = Set<String>()
        items = chosen
            .sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
            .filter { seen.insert($0.title.lowercased()).inserted }
        if all.isEmpty { lastError = "No news loaded. Check your connection." }
        loadedAt = Date()
        isLoading = false
    }

    nonisolated private static func fetch(_ source: NewsSource) async -> [NewsItem] {
        guard let url = URL(string: source.feed) else { return [] }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("Mozilla/5.0 (iPhone) ArtWeek", forHTTPHeaderField: "User-Agent")
        guard let response = try? await URLSession.shared.data(for: request) else { return [] }
        return RSSParser.parse(data: response.0, source: source.name)
    }
}

/// Minimal RSS 2.0 and Atom parser.
final class RSSParser: NSObject, XMLParserDelegate {
    private var items: [NewsItem] = []
    private var source = ""
    private var current: [String: String] = [:]
    private var inItem = false
    private var element = ""
    private var buffer = ""

    static func parse(data: Data, source: String) -> [NewsItem] {
        let delegate = RSSParser()
        delegate.source = source
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.items
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String] = [:]) {
        if name == "item" || name == "entry" {
            inItem = true
            current = [:]
        }
        element = name
        buffer = ""
        if inItem, name == "link", let href = attributes["href"], current["link"] == nil {
            current["link"] = href
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { buffer += string }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        buffer += String(data: CDATABlock, encoding: .utf8) ?? ""
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        let text = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
        if inItem {
            switch name {
            case "title": current["title"] = text
            case "link": if !text.isEmpty { current["link"] = text }
            case "description", "summary": current["summary"] = text
            case "pubDate", "published", "updated", "dc:date":
                if current["date"] == nil { current["date"] = text }
            case "item", "entry":
                inItem = false
                if let title = current["title"], let linkText = current["link"], let link = URL(string: linkText) {
                    items.append(NewsItem(id: linkText, title: Self.clean(title),
                                          summary: Self.clean(current["summary"] ?? ""),
                                          link: link, source: source, date: Self.date(current["date"])))
                }
            default: break
            }
        }
        buffer = ""
    }

    private static func clean(_ html: String) -> String {
        var s = html.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        for (k, v) in ["&amp;": "&", "&quot;": "\"", "&#39;": "'", "&#8217;": "’", "&#8216;": "‘",
                       "&#8220;": "“", "&#8221;": "”", "&nbsp;": " ", "&#8211;": "–", "&#8212;": "—", "&hellip;": "…", "&#8230;": "…"] {
            s = s.replacingOccurrences(of: k, with: v)
        }
        s = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count > 280 ? String(trimmed.prefix(277)) + "…" : trimmed
    }

    private static func date(_ s: String?) -> Date? {
        guard let s else { return nil }
        let rfc = DateFormatter()
        rfc.locale = Locale(identifier: "en_US_POSIX")
        for format in ["EEE, dd MMM yyyy HH:mm:ss Z", "EEE, dd MMM yyyy HH:mm:ss zzz", "EEE, d MMM yyyy HH:mm:ss Z"] {
            rfc.dateFormat = format
            if let d = rfc.date(from: s) { return d }
        }
        return ISO8601DateFormatter().date(from: s)
    }
}

struct NewsRow: View {
    let item: NewsItem
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.title).font(.headline)
            if !item.summary.isEmpty {
                Text(item.summary).font(.subheadline).foregroundStyle(.secondary).lineLimit(3)
            }
            HStack(spacing: 4) {
                Text(item.source)
                if let date = item.date {
                    Text("·")
                    Text(date, style: .relative)
                }
            }
            .font(.caption)
            .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }
}

struct NewsListView: View {
    @EnvironmentObject var content: ContentStore
    @EnvironmentObject var news: NewsStore
    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            if news.isLoading && news.items.isEmpty {
                ProgressView()
            }
            if let error = news.lastError {
                Text(error).foregroundStyle(.secondary)
            }
            ForEach(news.items) { item in
                Button { openURL(item.link) } label: { NewsRow(item: item) }
                    .buttonStyle(.plain)
            }
            Section {
                Text("Headlines and teasers from \(content.newsSources.map(\.name).joined(separator: ", ")). Tap a story to read it on the publisher's site.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Market Brief")
        .refreshable { await news.refresh(sources: content.newsSources, keywords: content.newsKeywords) }
        .task { await news.refreshIfNeeded(sources: content.newsSources, keywords: content.newsKeywords) }
    }
}
