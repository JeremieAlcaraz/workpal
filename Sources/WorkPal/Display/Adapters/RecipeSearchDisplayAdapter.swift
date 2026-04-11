import Foundation

/// Adapter that bridges RecipeSearchEngine results to DisplayContent.
///
/// Converts RecipeSearchResult items to DisplayItem for use with the display system.
final class RecipeSearchDisplayAdapter {
    /// The underlying search engine.
    private let searchEngine: RecipeSearchEngine

    /// All available recipes (source data).
    private var recipes: [Recipe] = []

    /// Current search results.
    private(set) var currentResults: [RecipeSearchResult] = []

    /// Current display items (DisplayContent).
    private(set) var displayItems: [DisplayItem] = []

    /// Callback when results change.
    var onResultsChanged: (([DisplayItem]) -> Void)?

    // MARK: - Initialization

    init(searchEngine: RecipeSearchEngine = RecipeSearchEngine()) {
        self.searchEngine = searchEngine
    }

    // MARK: - Public API

    /// Loads recipes into the adapter.
    /// - Parameter recipes: Array of recipes to manage
    func loadRecipes(_ recipes: [Recipe]) {
        self.recipes = recipes
        // Start with all recipes as results
        self.currentResults = recipes.map { RecipeSearchResult(recipe: $0, score: 0) }
        self.displayItems = self.currentResults.map { DisplayItem(recipe: $0.recipe) }
        onResultsChanged?(displayItems)
    }

    /// Performs a search query.
    /// - Parameter query: Search query string
    /// - Returns: Array of DisplayItem matching the query
    @discardableResult
    func search(query: String) -> [DisplayItem] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmedQuery.isEmpty {
            // Return all recipes when query is empty
            currentResults = recipes.map { RecipeSearchResult(recipe: $0, score: 0) }
        } else {
            currentResults = searchEngine.search(query: trimmedQuery, in: recipes)
        }

        displayItems = currentResults.map { DisplayItem(recipe: $0.recipe) }
        onResultsChanged?(displayItems)
        return displayItems
    }

    /// Returns all display items without filtering.
    var allItems: [DisplayItem] {
        recipes.map { DisplayItem(recipe: $0) }
    }

    /// Returns the Recipe for a given display item.
    func recipe(for item: DisplayItem) -> Recipe? {
        item.recipe
    }

    /// Returns the RecipeSearchResult for a given display item.
    func searchResult(for item: DisplayItem) -> RecipeSearchResult? {
        currentResults.first { $0.recipe.id == item.recipe.id }
    }

    /// Filters items by source.
    func filterBySource(_ source: String) {
        if source == "All" {
            currentResults = recipes.map { RecipeSearchResult(recipe: $0, score: 0) }
        } else {
            currentResults = recipes
                .filter { $0.tags.contains(source) || $0.keywords.contains(source) }
                .map { RecipeSearchResult(recipe: $0, score: 0) }
        }
        displayItems = currentResults.map { DisplayItem(recipe: $0.recipe) }
        onResultsChanged?(displayItems)
    }

    /// Filters items by risk level.
    func filterByRisk(_ risk: RecipeRisk) {
        currentResults = recipes
            .filter { $0.risk == risk }
            .map { RecipeSearchResult(recipe: $0, score: 0) }
        displayItems = currentResults.map { DisplayItem(recipe: $0.recipe) }
        onResultsChanged?(displayItems)
    }

    /// Filters safe items only.
    func showSafeOnly(_ safeOnly: Bool) {
        if safeOnly {
            filterByRisk(.safe)
        } else {
            currentResults = recipes.map { RecipeSearchResult(recipe: $0, score: 0) }
            displayItems = currentResults.map { DisplayItem(recipe: $0.recipe) }
            onResultsChanged?(displayItems)
        }
    }
}

// MARK: - Search Sources

extension RecipeSearchDisplayAdapter {
    /// Returns available sources based on loaded recipes.
    var availableSources: [String] {
        var sources = Set<String>()
        for recipe in recipes {
            sources.formUnion(recipe.tags)
            sources.formUnion(recipe.keywords)
        }
        return ["All"] + sources.sorted()
    }

    /// Returns available filters based on loaded recipes.
    var availableFilters: [String] {
        var risks = Set<RecipeRisk>()
        for recipe in recipes {
            risks.insert(recipe.risk)
        }
        return risks.map { risk in
            switch risk {
            case .safe: return "Safe"
            case .confirm: return "Confirm"
            case .danger: return "Danger"
            }
        }
    }
}
