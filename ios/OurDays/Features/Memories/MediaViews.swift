import PhotosUI
import SwiftUI
import UIKit

/// Downscales and JPEG-encodes picked photos before upload (spec §17: media compression).
enum ImageCompressor {
    static func prepare(_ data: Data) throws -> (original: Data, thumbnail: Data) {
        guard let image = UIImage(data: data) else { throw MediaError.unreadable }
        guard let original = resized(image, maxSide: 2048).jpegData(compressionQuality: 0.82),
              let thumbnail = resized(image, maxSide: 400).jpegData(compressionQuality: 0.7) else { throw MediaError.unreadable }
        if original.count > 20 * 1024 * 1024 { throw MediaError.tooLarge }
        return (original, thumbnail)
    }

    static func resized(_ image: UIImage, maxSide: CGFloat) -> UIImage {
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

/// Small in-memory cache for thumbnails (bounded; purged by iOS under pressure).
final class ThumbnailCache: @unchecked Sendable {
    static let shared = ThumbnailCache()
    private let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.totalCostLimit = 40 * 1024 * 1024
        return c
    }()

    func image(for id: String) -> UIImage? { cache.object(forKey: id as NSString) }
    func store(_ image: UIImage, for id: String, cost: Int) { cache.setObject(image, forKey: id as NSString, cost: cost) }
    func removeAll() { cache.removeAllObjects() }
}

/// Loads a thumbnail through the repository (authenticated; no public URL).
struct MediaThumbnail: View {
    let mediaID: String
    let repository: MediaRepository
    @Environment(\.palette) private var palette
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        ZStack {
            Rectangle().fill(palette.heroGradient)
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else if failed {
                Image(systemName: "exclamationmark.triangle").foregroundStyle(palette.textSecondary)
            } else {
                ProgressView()
            }
        }
        .clipped()
        .task(id: mediaID) {
            if let cached = ThumbnailCache.shared.image(for: mediaID) {
                image = cached
                return
            }
            do {
                let data = try await repository.thumbnail(mediaID: mediaID)
                if let ui = UIImage(data: data) {
                    ThumbnailCache.shared.store(ui, for: mediaID, cost: data.count)
                    image = ui
                }
            } catch {
                failed = true
            }
        }
        .accessibilityLabel(Text("media.photo"))
    }
}

/// Full-screen photo with pinch-to-zoom and swipe between photos (spec §5.4).
struct MediaViewer: View {
    let mediaIDs: [String]
    @State var selection: String
    let repository: MediaRepository
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            TabView(selection: $selection) {
                ForEach(mediaIDs, id: \.self) { id in
                    ZoomableImage(mediaID: id, repository: repository).tag(id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: mediaIDs.count > 1 ? .always : .never))
            .background(Color.black.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.close") { dismiss() }.foregroundStyle(.white)
                }
            }
        }
    }
}

private struct ZoomableImage: View {
    let mediaID: String
    let repository: MediaRepository
    @State private var image: UIImage?
    @State private var scale: CGFloat = 1

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(scale)
                    .gesture(MagnifyGesture().onChanged { scale = max(1, min($0.magnification, 4)) }.onEnded { _ in
                        withAnimation(.spring) { if scale < 1.1 { scale = 1 } }
                    })
                    .onTapGesture(count: 2) { withAnimation(.spring) { scale = scale > 1 ? 1 : 2 } }
            } else {
                ProgressView().tint(.white)
            }
        }
        .task {
            if let data = try? await repository.original(mediaID: mediaID) { image = UIImage(data: data) }
        }
    }
}

/// Photo picker section for the memory editor: limited picker, no full library permission (spec §5.5).
struct MemoryPhotoPicker: View {
    @Binding var items: [PhotosPickerItem]
    let existingCount: Int
    static let maxPhotos = 10

    var body: some View {
        PhotosPicker(
            selection: $items,
            maxSelectionCount: max(0, Self.maxPhotos - existingCount),
            matching: .images,
            photoLibrary: .shared()
        ) {
            Label("media.addPhotos", systemImage: "photo.badge.plus")
        }
        .disabled(existingCount >= Self.maxPhotos)
        if !items.isEmpty {
            Text("media.selected \(items.count)").font(.odCaption).foregroundStyle(.secondary)
        }
    }
}
