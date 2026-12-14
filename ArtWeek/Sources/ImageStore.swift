import SwiftUI
import UIKit
import ImageIO

/// One picture shown in the app: either bundled public-domain art or a photo the user added.
struct ArtImage: Identifiable, Hashable {
    enum Origin: Hashable { case bundled(String), user(URL) }
    let id: String
    let origin: Origin
    let title: String
    let caption: String
    let artistId: String
    let sourcePage: String?

    var isUserImage: Bool {
        if case .user = origin { return true }
        return false
    }
}

/// Loads and downsamples images, and stores the user's own images per artist.
final class ImageStore: ObservableObject {
    @Published private(set) var userImages: [String: [ArtImage]] = [:]

    private let cache = NSCache<NSString, UIImage>()
    private let userRoot: URL

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        userRoot = docs.appendingPathComponent("UserImages", isDirectory: true)
        try? FileManager.default.createDirectory(at: userRoot, withIntermediateDirectories: true)
        reloadUserImages()
    }

    // MARK: Loading

    func image(_ art: ArtImage, maxPixel: CGFloat) -> UIImage? {
        let key = "\(art.id)@\(Int(maxPixel))" as NSString
        if let hit = cache.object(forKey: key) { return hit }
        let url: URL?
        switch art.origin {
        case .bundled(let file):
            let name = (file as NSString).deletingPathExtension
            let ext = (file as NSString).pathExtension
            url = Bundle.main.url(forResource: name, withExtension: ext)
        case .user(let u):
            url = u
        }
        guard let url, let img = Self.downsample(url: url, maxPixel: maxPixel) else { return nil }
        cache.setObject(img, forKey: key)
        return img
    }

    static func downsample(url: URL, maxPixel: CGFloat) -> UIImage? {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, options) else { return nil }
        let thumbOptions = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ] as CFDictionary
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions) else { return nil }
        return UIImage(cgImage: cg)
    }

    // MARK: Images for an artist

    func images(for artist: Artist) -> [ArtImage] {
        let bundled = artist.artworks.filter(Self.isBundled).map {
            ArtImage(id: $0.file, origin: .bundled($0.file), title: $0.title,
                     caption: "\($0.date) · \($0.source)", artistId: artist.id, sourcePage: $0.page)
        }
        return bundled + (userImages[artist.id] ?? [])
    }

    /// Some images are downloaded at build time and may be missing; hide those.
    private static var bundledCache: [String: Bool] = [:]
    private static let bundledLock = NSLock()

    static func isBundled(_ artwork: Artwork) -> Bool {
        bundledLock.lock(); defer { bundledLock.unlock() }
        if let known = bundledCache[artwork.file] { return known }
        let name = (artwork.file as NSString).deletingPathExtension
        let ext = (artwork.file as NSString).pathExtension
        let exists = Bundle.main.url(forResource: name, withExtension: ext) != nil
        bundledCache[artwork.file] = exists
        return exists
    }

    // MARK: User images

    func addUserImage(data: Data, artistId: String, title: String) {
        guard let ui = UIImage(data: data) else { return }
        let resized = Self.resize(ui, maxSide: 1600)
        guard let jpeg = resized.jpegData(compressionQuality: 0.82) else { return }
        let dir = userRoot.appendingPathComponent(artistId, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let safeTitle = title.trimmingCharacters(in: .whitespaces).isEmpty ? "My image" : title
        let fileName = UUID().uuidString + ".jpg"
        try? jpeg.write(to: dir.appendingPathComponent(fileName))
        var titles = loadTitles()
        titles[fileName] = safeTitle
        saveTitles(titles)
        reloadUserImages()
    }

    func deleteUserImage(_ art: ArtImage) {
        guard case .user(let url) = art.origin else { return }
        try? FileManager.default.removeItem(at: url)
        var titles = loadTitles()
        titles.removeValue(forKey: url.lastPathComponent)
        saveTitles(titles)
        reloadUserImages()
    }

    private func reloadUserImages() {
        let titles = loadTitles()
        var result: [String: [ArtImage]] = [:]
        let fm = FileManager.default
        let artistDirs = (try? fm.contentsOfDirectory(at: userRoot, includingPropertiesForKeys: nil)) ?? []
        for dir in artistDirs where dir.hasDirectoryPath {
            let artistId = dir.lastPathComponent
            let files = ((try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.creationDateKey])) ?? [])
                .filter { $0.pathExtension.lowercased() == "jpg" }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
            result[artistId] = files.map {
                ArtImage(id: "user-\($0.lastPathComponent)", origin: .user($0),
                         title: titles[$0.lastPathComponent] ?? "My image",
                         caption: "Added by you", artistId: artistId, sourcePage: nil)
            }
        }
        userImages = result
    }

    private var titlesURL: URL { userRoot.appendingPathComponent("titles.json") }

    private func loadTitles() -> [String: String] {
        guard let data = try? Data(contentsOf: titlesURL),
              let dict = try? JSONDecoder().decode([String: String].self, from: data) else { return [:] }
        return dict
    }

    private func saveTitles(_ titles: [String: String]) {
        if let data = try? JSONEncoder().encode(titles) { try? data.write(to: titlesURL) }
    }

    private static func resize(_ image: UIImage, maxSide: CGFloat) -> UIImage {
        let size = image.size
        let scale = min(1, maxSide / max(size.width, size.height))
        guard scale < 1 else { return image }
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }
}

/// Shows an ArtImage, downsampled off the main thread.
struct ArtImageView: View {
    let art: ArtImage
    var maxPixel: CGFloat = 600
    var contentMode: ContentMode = .fill

    @EnvironmentObject var images: ImageStore
    @State private var uiImage: UIImage?

    var body: some View {
        ZStack {
            if let uiImage {
                Image(uiImage: uiImage)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                Rectangle().fill(.quaternary)
                    .overlay(ProgressView())
            }
        }
        .task(id: art.id) {
            let store = images
            let target = art
            let px = maxPixel
            let loaded = await Task.detached(priority: .userInitiated) {
                store.image(target, maxPixel: px)
            }.value
            uiImage = loaded
        }
    }
}
