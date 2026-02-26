import Foundation

struct RecipeSearchEngine {
    func search(query: String, in recipes: [Recipe]) -> [RecipeSearchResult] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else { return [] }

        let q = trimmedQuery.lowercased()
        let results = recipes.compactMap { recipe -> RecipeSearchResult? in
            let document = RecipeSearchDocument(recipe: recipe)
            let score = score(document: document, query: q)
            guard score > 0 else { return nil }
            return RecipeSearchResult(recipe: recipe, score: score)
        }

        return results.sorted {
            if $0.score == $1.score {
                return $0.recipe.title.localizedCaseInsensitiveCompare($1.recipe.title) == .orderedAscending
            }
            return $0.score > $1.score
        }
    }

    private func score(document: RecipeSearchDocument, query: String) -> Int {
        var score = 0

        let title = document.title.lowercased()
        let recipeID = document.recipeID.lowercased()
        let keywords = document.keywords.map { $0.lowercased() }
        let tags = document.tags.map { $0.lowercased() }

        if title == query { score += 600 }
        if recipeID == query { score += 550 }
        if title.hasPrefix(query) { score += 400 }
        if recipeID.hasPrefix(query) { score += 320 }
        if title.contains(query) { score += 220 }
        if recipeID.contains(query) { score += 180 }
        if keywords.contains(where: { $0 == query }) { score += 200 }
        if tags.contains(where: { $0 == query }) { score += 140 }
        if keywords.contains(where: { $0.contains(query) }) { score += 120 }
        if tags.contains(where: { $0.contains(query) }) { score += 90 }

        return score
    }
}
