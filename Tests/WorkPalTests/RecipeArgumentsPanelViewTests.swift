import AppKit
import Testing
@testable import WorkPal

@Test
@MainActor
func argumentsPanelShowsUpToThreeInputs() {
    let panel = RecipeArgumentsPanelView(frame: .init(x: 0, y: 0, width: 320, height: 240))
    let recipe = Recipe(
        id: "apps.memos-open",
        title: "Je veux voir mes memos",
        inputs: [
            RecipeInput(name: "tag", type: .string, required: false, defaultValue: nil, options: []),
            RecipeInput(name: "scope", type: .choice, required: false, defaultValue: "today", options: ["today", "week"]),
            RecipeInput(name: "sort", type: .string, required: false, defaultValue: "recent", options: []),
            RecipeInput(name: "extra", type: .string, required: false, defaultValue: nil, options: [])
        ],
        steps: [RecipeStep(run: "local.notify", cmd: nil, cwd: nil, timeoutMs: nil, method: nil, url: nil, headers: nil, json: nil, target: nil, title: "ok", body: nil)]
    )

    panel.configure(for: recipe)

    #expect(panel.visibleInputCount == 3)
    #expect(panel.isHidden == false)
}

@Test
@MainActor
func argumentsPanelCollectsDefaultValues() {
    let panel = RecipeArgumentsPanelView(frame: .init(x: 0, y: 0, width: 320, height: 240))
    let recipe = Recipe(
        id: "apps.memos-open",
        title: "Je veux voir mes memos",
        inputs: [
            RecipeInput(name: "tag", type: .string, required: false, defaultValue: "sport", options: [])
        ],
        steps: [RecipeStep(run: "local.notify", cmd: nil, cwd: nil, timeoutMs: nil, method: nil, url: nil, headers: nil, json: nil, target: nil, title: "ok", body: nil)]
    )

    panel.configure(for: recipe)

    #expect(panel.collectedValues()["tag"] == "sport")
}

@Test
@MainActor
func argumentsPanelCollectsChoiceDefaultValue() {
    let panel = RecipeArgumentsPanelView(frame: .init(x: 0, y: 0, width: 320, height: 240))
    let recipe = Recipe(
        id: "apps.memos-open",
        title: "Je veux voir mes memos",
        inputs: [
            RecipeInput(name: "preset", type: .choice, required: false, defaultValue: "today", options: ["today", "yesterday", "none"])
        ],
        steps: [RecipeStep(run: "local.notify", cmd: nil, cwd: nil, timeoutMs: nil, method: nil, url: nil, headers: nil, json: nil, target: nil, title: "ok", body: nil)]
    )

    panel.configure(for: recipe)

    #expect(panel.collectedValues()["preset"] == "today")
}

@Test
@MainActor
func argumentsPanelCollectsDateDefaultValue() {
    let panel = RecipeArgumentsPanelView(frame: .init(x: 0, y: 0, width: 320, height: 240))
    let recipe = Recipe(
        id: "apps.memos-open",
        title: "Je veux voir mes memos",
        inputs: [
            RecipeInput(name: "date", type: .date, required: false, defaultValue: "2026-04-15", options: [])
        ],
        steps: [RecipeStep(run: "local.notify", cmd: nil, cwd: nil, timeoutMs: nil, method: nil, url: nil, headers: nil, json: nil, target: nil, title: "ok", body: nil)]
    )

    panel.configure(for: recipe)

    #expect(panel.collectedValues()["date"] == "2026-04-15")
}

@Test
@MainActor
func argumentsPanelLeavesOptionalDateEmptyWithoutDefault() {
    let panel = RecipeArgumentsPanelView(frame: .init(x: 0, y: 0, width: 320, height: 240))
    let recipe = Recipe(
        id: "apps.memos-open",
        title: "Je veux voir mes memos",
        inputs: [
            RecipeInput(name: "date", type: .date, required: false, defaultValue: nil, options: [])
        ],
        steps: [RecipeStep(run: "local.notify", cmd: nil, cwd: nil, timeoutMs: nil, method: nil, url: nil, headers: nil, json: nil, target: nil, title: "ok", body: nil)]
    )

    panel.configure(for: recipe)

    #expect(panel.collectedValues()["date"] == "")
}

@Test
@MainActor
func argumentsPanelLeavesOptionalChoiceEmptyWithoutDefault() {
    let panel = RecipeArgumentsPanelView(frame: .init(x: 0, y: 0, width: 320, height: 240))
    let recipe = Recipe(
        id: "apps.memos-open",
        title: "Je veux voir mes memos",
        inputs: [
            RecipeInput(name: "preset", type: .choice, required: false, defaultValue: nil, options: ["today", "yesterday", "none"])
        ],
        steps: [RecipeStep(run: "local.notify", cmd: nil, cwd: nil, timeoutMs: nil, method: nil, url: nil, headers: nil, json: nil, target: nil, title: "ok", body: nil)]
    )

    panel.configure(for: recipe)

    #expect(panel.collectedValues()["preset"] == "")
}
