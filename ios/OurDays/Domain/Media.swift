import Foundation

/// Private couple media (spec §5.4, §12). V1 uploads photos; video playback/upload is a follow-up.
protocol MediaRepository: Sendable {
    /// Uploads an already-compressed JPEG and its thumbnail; returns the media id.
    func uploadImage(original: Data, thumbnail: Data, progress: @escaping @Sendable (Double) -> Void) async throws -> String
    func thumbnail(mediaID: String) async throws -> Data
    func original(mediaID: String) async throws -> Data
}

enum MediaError: Error, Equatable {
    case tooLarge
    case unreadable
}

actor InMemoryMediaRepository: MediaRepository {
    private var store: [String: (original: Data, thumbnail: Data)] = [:]

    func uploadImage(original: Data, thumbnail: Data, progress: @escaping @Sendable (Double) -> Void) async throws -> String {
        let id = UUID().uuidString
        store[id] = (original, thumbnail)
        progress(1)
        return id
    }

    func thumbnail(mediaID: String) async throws -> Data {
        guard let item = store[mediaID] else { throw DomainError.notFound }
        return item.thumbnail
    }

    func original(mediaID: String) async throws -> Data {
        guard let item = store[mediaID] else { throw DomainError.notFound }
        return item.original
    }
}
