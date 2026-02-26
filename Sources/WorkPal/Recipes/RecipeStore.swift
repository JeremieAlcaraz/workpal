import Foundation

struct RecipeStoreLoadReport {
    let loadedCount: Int
    let errorCount: Int
    let errors: [String]
}

final class RecipeStore {
    private let decoder: RecipeJSONDecoder
    private let validator: RecipeValidator
    private(set) var recipesByID: [String: Recipe] = [:]

    init(
        decoder: RecipeJSONDecoder = RecipeJSONDecoder(),
        validator: RecipeValidator = RecipeValidator()
    ) {
        self.decoder = decoder
        self.validator = validator
    }

    var allRecipes: [Recipe] {
        recipesByID.values.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    func loadAll(from directory: URL) -> RecipeStoreLoadReport {
        recipesByID.removeAll()

        let fileManager = FileManager.default
        guard let urls = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return RecipeStoreLoadReport(loadedCount: 0, errorCount: 1, errors: ["Cannot read directory: \(directory.path)"])
        }

        let jsonFiles = urls
            .filter { $0.pathExtension.lowercased() == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }

        var errors: [String] = []

        for fileURL in jsonFiles {
            do {
                let recipe = try decoder.decodeRecipe(fromFile: fileURL)
                try validator.validate(recipe)
                recipesByID[recipe.id] = recipe
            } catch {
                errors.append("\(fileURL.lastPathComponent): \(error.localizedDescription)")
            }
        }

        return RecipeStoreLoadReport(
            loadedCount: recipesByID.count,
            errorCount: errors.count,
            errors: errors
        )
    }

    func recipe(id: String) -> Recipe? {
        recipesByID[id]
    }
}
