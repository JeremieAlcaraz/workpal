import Foundation

/// Concrete DisplayContent implementation wrapping a Recipe.
///
/// Use this to adapt Recipe from RecipeModels into the display system.
/// Views can render DisplayItem without importing Recipe-specific logic.
///
/// ## Example
/// ```swift
/// let recipe = try decoder.decode(Recipe.self, from: data)
/// let item = DisplayItem(recipe: recipe)
/// // item is now DisplayContent, can be passed to any view
/// ```
struct DisplayItem: DisplayContent {
    let recipe: Recipe

    init(recipe: Recipe) {
        self.recipe = recipe
    }

    var displayId: String {
        recipe.id
    }

    var displayTitle: String {
        recipe.title
    }

    var displaySubtitle: String? {
        recipe.description
    }

    /// Returns "command.circle.fill" for recipes.
    /// This is a static icon; customize via DisplayItemConfig for dynamic icons.
    var displayIconName: String {
        "command.circle.fill"
    }

    var displayMetadata: DisplayMetadata {
        DisplayMetadata(from: recipe)
    }
}

// MARK: - Convenience Initializers

extension DisplayItem {
    /// Creates a DisplayItem from a Recipe only (description and metadata derived).
    static func from(_ recipe: Recipe) -> DisplayItem {
        DisplayItem(recipe: recipe)
    }

    /// Creates an array of DisplayItems from an array of Recipes.
    static func from(_ recipes: [Recipe]) -> [DisplayItem] {
        recipes.map { DisplayItem(recipe: $0) }
    }
}

// MARK: - Identifiable Conformance

extension DisplayItem: Identifiable {
    /// Provides Identifiable conformance for collection binding.
    var id: String { displayId }
}
