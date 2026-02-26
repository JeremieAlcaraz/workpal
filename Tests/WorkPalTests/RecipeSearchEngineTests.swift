import Testing
@testable import WorkPal

@Test
func searchReturnsEmptyWhenQueryIsEmpty() {
    let engine = RecipeSearchEngine()
    let recipes = [makeRecipe(id: "dev.echo", title: "Echo")]

    let results = engine.search(query: "   ", in: recipes)

    #expect(results.isEmpty)
}

@Test
func exactTitleMatchRanksAboveContainsMatch() {
    let engine = RecipeSearchEngine()
    let exact = makeRecipe(id: "dev.open", title: "Open")
    let contains = makeRecipe(id: "dev.open.browser", title: "Open Browser")

    let results = engine.search(query: "open", in: [contains, exact])

    #expect(results.count == 2)
    #expect(results.first?.recipe.id == exact.id)
    #expect(results.first?.score ?? 0 > results.last?.score ?? 0)
}

@Test
func prefixTitleMatchRanksAboveContainsIdMatch() {
    let engine = RecipeSearchEngine()
    let prefixTitle = makeRecipe(id: "dev.workspace", title: "Workspace")
    let containsID = makeRecipe(id: "apps.open-workspace", title: "Something else")

    let results = engine.search(query: "work", in: [containsID, prefixTitle])

    #expect(results.count == 2)
    #expect(results.first?.recipe.id == prefixTitle.id)
}

@Test
func tiesAreSortedByTitleAscending() {
    let engine = RecipeSearchEngine()
    let alpha = makeRecipe(id: "dev.alpha", title: "Alpha")
    let beta = makeRecipe(id: "dev.beta", title: "Beta")

    let results = engine.search(query: "dev", in: [beta, alpha])

    #expect(results.count == 2)
    #expect(results[0].recipe.title == "Alpha")
    #expect(results[1].recipe.title == "Beta")
}

@Test
func keywordExactMatchImprovesScore() {
    let engine = RecipeSearchEngine()
    let keywordMatch = makeRecipe(
        id: "sys.notify-break",
        title: "Break Reminder",
        keywords: ["pause"]
    )
    let plainContains = makeRecipe(
        id: "sys.pause-task",
        title: "Task Control"
    )

    let results = engine.search(query: "pause", in: [plainContains, keywordMatch])

    #expect(results.count == 2)
    #expect(results.first?.recipe.id == keywordMatch.id)
}

private func makeRecipe(
    id: String,
    title: String,
    keywords: [String] = [],
    tags: [String] = []
) -> Recipe {
    Recipe(
        id: id,
        title: title,
        keywords: keywords,
        tags: tags,
        steps: [
            RecipeStep(
                run: "local.notify",
                cmd: nil,
                cwd: nil,
                timeoutMs: nil,
                method: nil,
                url: nil,
                headers: nil,
                json: nil,
                target: nil,
                title: "Test",
                body: "Test"
            )
        ]
    )
}
