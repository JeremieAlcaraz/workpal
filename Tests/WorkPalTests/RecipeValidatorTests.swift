import Testing
@testable import WorkPal

@Test
func validatorAcceptsValidRecipe() throws {
    let validator = RecipeValidator()
    let recipe = makeRecipe(
        id: "dev.quick-check",
        title: "Quick Check",
        steps: [makeNotifyStep(title: "Done")]
    )

    try validator.validate(recipe)
}

@Test
func validatorRejectsMissingID() throws {
    let validator = RecipeValidator()
    let recipe = makeRecipe(
        id: "   ",
        title: "Quick Check",
        steps: [makeNotifyStep(title: "Done")]
    )

    do {
        try validator.validate(recipe)
        Issue.record("Expected missingID error")
    } catch let error as RecipeValidationError {
        switch error {
        case .missingID:
            #expect(Bool(true))
        default:
            Issue.record("Expected .missingID, got \(error.localizedDescription)")
        }
    } catch {
        Issue.record("Expected RecipeValidationError, got \(error.localizedDescription)")
    }
}

@Test
func validatorRejectsUnknownStepRun() throws {
    let validator = RecipeValidator()
    let recipe = makeRecipe(
        id: "dev.unknown",
        title: "Unknown",
        steps: [makeStep(run: "local.unknown")]
    )

    do {
        try validator.validate(recipe)
        Issue.record("Expected unknownRun error")
    } catch let error as RecipeValidationError {
        switch error {
        case .unknownRun(let stepIndex, let run):
            #expect(stepIndex == 1)
            #expect(run == "local.unknown")
        default:
            Issue.record("Expected .unknownRun, got \(error.localizedDescription)")
        }
    } catch {
        Issue.record("Expected RecipeValidationError, got \(error.localizedDescription)")
    }
}

@Test
func validatorRejectsInvalidShellPayload() throws {
    let validator = RecipeValidator()
    let invalidShell = RecipeStep(
        run: "local.shell",
        cmd: [],
        cwd: nil,
        timeoutMs: nil,
        method: nil,
        url: nil,
        headers: nil,
        json: nil,
        target: nil,
        title: nil,
        body: nil
    )
    let recipe = makeRecipe(
        id: "dev.bad-shell",
        title: "Bad shell",
        steps: [invalidShell]
    )

    do {
        try validator.validate(recipe)
        Issue.record("Expected invalidStepPayload error")
    } catch let error as RecipeValidationError {
        switch error {
        case .invalidStepPayload(let stepIndex, _):
            #expect(stepIndex == 1)
        default:
            Issue.record("Expected .invalidStepPayload, got \(error.localizedDescription)")
        }
    } catch {
        Issue.record("Expected RecipeValidationError, got \(error.localizedDescription)")
    }
}

private func makeRecipe(id: String, title: String, steps: [RecipeStep]) -> Recipe {
    Recipe(id: id, title: title, steps: steps)
}

private func makeNotifyStep(title: String) -> RecipeStep {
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
        title: title,
        body: "Body"
    )
}

private func makeStep(run: String) -> RecipeStep {
    RecipeStep(
        run: run,
        cmd: nil,
        cwd: nil,
        timeoutMs: nil,
        method: nil,
        url: nil,
        headers: nil,
        json: nil,
        target: nil,
        title: nil,
        body: nil
    )
}
