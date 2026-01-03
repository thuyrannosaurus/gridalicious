import SwiftUI
import Foundation
import Combine
import PhotosUI
import UniformTypeIdentifiers

struct GridSettings: Codable, Hashable {
    var spacing: CGFloat = 8
    var color: ColorCodable = .init(color: .red)
    var showHorizontal: Bool = false
    var offsetX: CGFloat = 0
    var offsetY: CGFloat = 0
}

struct ScreenshotItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var filename: String // original image filename stored on disk
    var thumbnailFilename: String // thumbnail filename stored on disk
    var createdAt: Date = Date()
    var lastUsed: Date = Date()
    var title: String? = nil
    var settings: GridSettings = GridSettings()
}

// Codable wrapper for Color using RGBA and opacity
struct ColorCodable: Codable, Hashable {
    var red: Double
    var green: Double
    var blue: Double
    var opacity: Double

    init(red: Double, green: Double, blue: Double, opacity: Double = 1.0) {
        self.red = red; self.green = green; self.blue = blue; self.opacity = opacity
    }

    init(color: Color) {
        #if canImport(UIKit)
        let ui = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard ui.getRed(&r, green: &g, blue: &b, alpha: &a) else { self.init(red: 1, green: 0, blue: 0, opacity: 1); return }
        self.init(red: Double(r), green: Double(g), blue: Double(b), opacity: Double(a))
        #else
        self.init(red: 1, green: 0, blue: 0, opacity: 1)
        #endif
    }

    var swiftUIColor: Color { Color(red: red, green: green, blue: blue, opacity: opacity) }
}

@MainActor
final class LibraryViewModel: ObservableObject {
    @Published private(set) var items: [ScreenshotItem] = []
    @Published var importSelection: PhotosPickerItem? = nil
    private let metadataStore = MetadataStore()
    private let imageStore = ImageStore()

    init() {
        load()
    }

    func load() {
        items = metadataStore.load()
            .sorted(by: { $0.lastUsed > $1.lastUsed })
    }

    func delete(at offsets: IndexSet) {
        let toDelete = offsets.map { items[$0] }
        for item in toDelete { imageStore.delete(item: item) }
        items.remove(atOffsets: offsets)
        metadataStore.save(items)
    }

    func delete(item: ScreenshotItem) {
        if let idx = items.firstIndex(of: item) {
            imageStore.delete(item: item)
            items.remove(at: idx)
            metadataStore.save(items)
        }
    }

    func update(_ item: ScreenshotItem) {
        if let idx = items.firstIndex(where: { $0.id == item.id }) {
            items[idx] = item
            metadataStore.save(items)
        }
    }

    func importImage(from pickerItem: PhotosPickerItem?) async {
        guard let pickerItem else { return }
        do {
            if let data = try await pickerItem.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                let saved = try imageStore.save(image: image)
                let item = ScreenshotItem(filename: saved.full.filename,
                                          thumbnailFilename: saved.thumb.filename)
                items.insert(item, at: 0)
                metadataStore.save(items)
            }
        } catch {
            print("Import error: \(error)")
        }
    }
}

final class MetadataStore {
    private let key = "gridalicious.metadata"
    func load() -> [ScreenshotItem] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        do { return try JSONDecoder().decode([ScreenshotItem].self, from: data) }
        catch { print("Metadata decode error: \(error)"); return [] }
    }
    func save(_ items: [ScreenshotItem]) {
        do { let data = try JSONEncoder().encode(items); UserDefaults.standard.set(data, forKey: key) }
        catch { print("Metadata encode error: \(error)") }
    }
}

struct SavedFilenames { let filename: String; let thumbnailFilename: String }

final class ImageStore {
    private let fileManager = FileManager.default
    private lazy var directoryURL: URL = {
        let urls = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)
        let dir = urls[0].appendingPathComponent("Gridalicious", isDirectory: true)
        try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    func url(for filename: String) -> URL { directoryURL.appendingPathComponent(filename) }

    func loadImage(filename: String) -> UIImage? {
        let url = url(for: filename)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    func save(image: UIImage) throws -> (full: SavedFilenames, thumb: SavedFilenames) {
        let id = UUID().uuidString
        let fullName = "\(id).jpg"
        let thumbName = "\(id)_thumb.jpg"

        // Full
        if let data = image.jpegData(compressionQuality: 0.9) {
            try data.write(to: url(for: fullName), options: .atomic)
        }
        // Thumbnail (downscale)
        let maxSide: CGFloat = 300
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let thumbSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: thumbSize)
        let thumb = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: thumbSize)) }
        if let data = thumb.jpegData(compressionQuality: 0.8) {
            try data.write(to: url(for: thumbName), options: .atomic)
        }

        return (SavedFilenames(filename: fullName, thumbnailFilename: fullName),
                SavedFilenames(filename: thumbName, thumbnailFilename: thumbName))
    }

    func delete(item: ScreenshotItem) {
        try? fileManager.removeItem(at: url(for: item.filename))
        try? fileManager.removeItem(at: url(for: item.thumbnailFilename))
    }
}

