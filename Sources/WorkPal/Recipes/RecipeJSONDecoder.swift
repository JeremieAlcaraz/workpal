import Foundation

enum RecipeDecodingError: Error, LocalizedError {
    case unreadableFile(URL)
    case invalidJSON(URL, Error)

    var errorDescription: String? {
        switch self {
        case .unreadableFile(let url):
            return "Could not read recipe file: \(url.path)"
        case .invalidJSON(let url, let underlying):
            return "Invalid recipe JSON in \(url.lastPathComponent): \(underlying.localizedDescription)"
        }
    }
}

struct RecipeJSONDecoder {
    private let decoder: JSONDecoder

    init() {
        self.decoder = JSONDecoder()
    }

    func decodeRecipe(from data: Data) throws -> Recipe {
        try decoder.decode(Recipe.self, from: data)
    }

    func decodeRecipe(fromFile url: URL) throws -> Recipe {
        guard let data = try? Data(contentsOf: url) else {
            throw RecipeDecodingError.unreadableFile(url)
        }

        do {
            return try decodeRecipe(from: data)
        } catch {
            throw RecipeDecodingError.invalidJSON(url, error)
        }
    }
}
