import WidgetKit
import UIKit
import SwiftUI
import ImageIO

/// Home Screen widget: Artist of the Day with one of their works.
/// Reads content.json and images straight from the containing app's bundle,
/// so it needs no App Group (the app works the same with or without the widget).

struct ArtistEntry: TimelineEntry {
    let date: Date
    let name: String
    let detail: String
    let workTitle: String
    let image: UIImage?
}

struct ArtistProvider: TimelineProvider {
    func placeholder(in context: Context) -> ArtistEntry {
        ArtistEntry(date: Date(), name: "Claude Monet", detail: "1840–1926 · Impressionism", workTitle: "Water Lilies", image: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (ArtistEntry) -> Void) {
        completion(Self.entry(for: Date(), family: context.family))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ArtistEntry>) -> Void) {
        let now = Date()
        let entry = Self.entry(for: now, family: context.family)
        let tomorrow = Calendar.current.startOfDay(for: now.addingTimeInterval(86_400)).addingTimeInterval(60)
        completion(Timeline(entries: [entry], policy: .after(tomorrow)))
    }

    /// The containing app's bundle: Art Week.app/PlugIns/ArtWeekWidget.appex -> Art Week.app
    private static var appBundleURL: URL {
        Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
    }

    static func entry(for date: Date, family: WidgetFamily) -> ArtistEntry {
        let contentURL = appBundleURL.appendingPathComponent("content.json")
        guard let data = try? Data(contentsOf: contentURL),
              let bundle = try? JSONDecoder().decode(ContentBundle.self, from: data),
              let artist = Artist.ofTheDay(in: bundle.artists, date: date) else {
            return ArtistEntry(date: date, name: "Art Week", detail: "Open the app to start", workTitle: "", image: nil)
        }
        let work = artist.artworks.first {
            FileManager.default.fileExists(atPath: appBundleURL.appendingPathComponent($0.file).path)
        }
        let maxPixel: CGFloat = family == .systemSmall ? 500 : 800
        let image = work.flatMap { downsample(appBundleURL.appendingPathComponent($0.file), maxPixel: maxPixel) }
        return ArtistEntry(date: date, name: artist.name, detail: "\(artist.lifespan) · \(artist.era)",
                           workTitle: work?.title ?? artist.topWorks.first?.title ?? "", image: image)
    }

    private static func downsample(_ url: URL, maxPixel: CGFloat) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ] as CFDictionary
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        return UIImage(cgImage: cg)
    }
}

struct ArtistWidgetView: View {
    let entry: ArtistEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        layout
            .containerBackground(for: .widget) {
                if family == .systemSmall, let image = entry.image {
                    ZStack {
                        Image(uiImage: image).resizable().aspectRatio(contentMode: .fill)
                        LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .center, endPoint: .bottom)
                    }
                } else {
                    Color(.systemBackground)
                }
            }
    }

    @ViewBuilder
    private var layout: some View {
        switch family {
        case .systemSmall:
            VStack(alignment: .leading, spacing: 2) {
                Spacer()
                Text("Artist of the Day").font(.caption2.weight(.semibold)).opacity(0.85)
                Text(entry.name).font(.system(.headline, design: .serif)).lineLimit(2)
            }
            .foregroundStyle(entry.image == nil ? Color.primary : Color.white)
            .frame(maxWidth: .infinity, alignment: .leading)
        case .systemMedium:
            HStack(spacing: 12) {
                artImage
                    .frame(width: 130)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                textBlock
            }
        default:
            VStack(alignment: .leading, spacing: 10) {
                artImage
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                textBlock
            }
        }
    }

    @ViewBuilder
    private var artImage: some View {
        if let image = entry.image {
            Image(uiImage: image).resizable().aspectRatio(contentMode: .fill)
        } else {
            Rectangle().fill(.quaternary)
        }
    }

    private var textBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Artist of the Day").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            Text(entry.name).font(.system(.title3, design: .serif).weight(.semibold)).lineLimit(2)
            Text(entry.detail).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            if !entry.workTitle.isEmpty {
                Text(entry.workTitle).font(.caption).italic().lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ArtWeekWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ArtistOfTheDay", provider: ArtistProvider()) { entry in
            ArtistWidgetView(entry: entry)
        }
        .configurationDisplayName("Artist of the Day")
        .description("Today's artist and one of their works.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct ArtWeekWidgetBundle: WidgetBundle {
    var body: some Widget {
        ArtWeekWidget()
    }
}
