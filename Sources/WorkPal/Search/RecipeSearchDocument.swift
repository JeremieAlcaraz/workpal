import Foundation

struct RecipeSearchDocument {
    let recipeID: String
    let title: String
    let keywords: [String]
    let tags: [String]

    init(recipe: Recipe) {
        self.recipeID = recipe.id
        self.title = recipe.title
        self.keywords = recipe.keywords
        self.tags = recipe.tags
    }
}
