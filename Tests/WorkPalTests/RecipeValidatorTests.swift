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

@Test
func validatorAcceptsUpToThreeInputs() throws {
    let validator = RecipeValidator()
    let recipe = makeRecipe(
        id: "apps.memos-open",
        title: "Je veux voir mes memos",
        inputs: [
            makeInput(name: "tag"),
            makeInput(name: "scope"),
            makeInput(name: "sort")
        ],
        steps: [makeNotifyStep(title: "Done")]
    )

    try validator.validate(recipe)
}

@Test
func validatorRejectsMoreThanThreeInputs() throws {
    let validator = RecipeValidator()
    let recipe = makeRecipe(
        id: "apps.too-many-inputs",
        title: "Too many",
        inputs: [
            makeInput(name: "a"),
            makeInput(name: "b"),
            makeInput(name: "c"),
            makeInput(name: "d")
        ],
        steps: [makeNotifyStep(title: "Done")]
    )

    do {
        try validator.validate(recipe)
        Issue.record("Expected tooManyInputs error")
    } catch let error as RecipeValidationError {
        switch error {
        case .tooManyInputs(let count, let max):
            #expect(count == 4)
            #expect(max == 3)
        default:
            Issue.record("Expected .tooManyInputs, got \(error.localizedDescription)")
        }
    } catch {
        Issue.record("Expected RecipeValidationError, got \(error.localizedDescription)")
    }
}

@Test
func validatorRejectsDuplicateInputNames() throws {
    let validator = RecipeValidator()
    let recipe = makeRecipe(
        id: "apps.duplicate-inputs",
        title: "Duplicate inputs",
        inputs: [
            makeInput(name: "tag"),
            makeInput(name: "Tag")
        ],
        steps: [makeNotifyStep(title: "Done")]
    )

    do {
        try validator.validate(recipe)
        Issue.record("Expected duplicateInputName error")
    } catch let error as RecipeValidationError {
        switch error {
        case .duplicateInputName(let name):
            #expect(name == "Tag")
        default:
            Issue.record("Expected .duplicateInputName, got \(error.localizedDescription)")
        }
    } catch {
        Issue.record("Expected RecipeValidationError, got \(error.localizedDescription)")
    }
}

@Test
func validatorRejectsChoiceInputWithoutOptions() throws {
    let validator = RecipeValidator()
    let recipe = makeRecipe(
        id: "apps.choice-no-options",
        title: "Choice without options",
        inputs: [makeInput(name: "scope", type: .choice, options: [])],
        steps: [makeNotifyStep(title: "Done")]
    )

    do {
        try validator.validate(recipe)
        Issue.record("Expected invalidInput error")
    } catch let error as RecipeValidationError {
        switch error {
        case .invalidInput(let name, _):
            #expect(name == "scope")
        default:
            Issue.record("Expected .invalidInput, got \(error.localizedDescription)")
        }
    } catch {
        Issue.record("Expected RecipeValidationError, got \(error.localizedDescription)")
    }
}

@Test
func validatorRejectsChoiceDefaultOutsideOptions() throws {
    let validator = RecipeValidator()
    let recipe = makeRecipe(
        id: "apps.choice-invalid-default",
        title: "Choice invalid default",
        inputs: [makeInput(name: "scope", type: .choice, defaultValue: "all", options: ["today", "week"])],
        steps: [makeNotifyStep(title: "Done")]
    )

    do {
        try validator.validate(recipe)
        Issue.record("Expected invalidInput error")
    } catch let error as RecipeValidationError {
        switch error {
        case .invalidInput(let name, _):
            #expect(name == "scope")
        default:
            Issue.record("Expected .invalidInput, got \(error.localizedDescription)")
        }
    } catch {
        Issue.record("Expected RecipeValidationError, got \(error.localizedDescription)")
    }
}

@Test
func validatorAcceptsOptionalDateInputWithValidDefault() throws {
    let validator = RecipeValidator()
    let recipe = makeRecipe(
        id: "apps.date-valid-default",
        title: "Date valid default",
        inputs: [makeInput(name: "date", type: .date, defaultValue: "2026-04-15")],
        steps: [makeNotifyStep(title: "Done")]
    )

    try validator.validate(recipe)
}

@Test
func validatorRejectsDateInputWithInvalidDefaultFormat() throws {
    let validator = RecipeValidator()
    let recipe = makeRecipe(
        id: "apps.date-invalid-default",
        title: "Date invalid default",
        inputs: [makeInput(name: "date", type: .date, defaultValue: "15/04/2026")],
        steps: [makeNotifyStep(title: "Done")]
    )

    do {
        try validator.validate(recipe)
        Issue.record("Expected invalidInput error")
    } catch let error as RecipeValidationError {
        switch error {
        case .invalidInput(let name, _):
            #expect(name == "date")
        default:
            Issue.record("Expected .invalidInput, got \(error.localizedDescription)")
        }
    } catch {
        Issue.record("Expected RecipeValidationError, got \(error.localizedDescription)")
    }
}

@Test
func validatorAcceptsOptionalDateInputWithEmptyDefault() throws {
    let validator = RecipeValidator()
    let recipe = makeRecipe(
        id: "apps.date-empty-default",
        title: "Date empty default",
        inputs: [makeInput(name: "date", type: .date, defaultValue: "   ")],
        steps: [makeNotifyStep(title: "Done")]
    )

    try validator.validate(recipe)
}

@Test
func validatorRejectsRequiredInputWithEmptyDefault() throws {
    let validator = RecipeValidator()
    let recipe = makeRecipe(
        id: "apps.required-empty-default",
        title: "Required empty default",
        inputs: [makeInput(name: "tag", required: true, defaultValue: "   ")],
        steps: [makeNotifyStep(title: "Done")]
    )

    do {
        try validator.validate(recipe)
        Issue.record("Expected invalidInput error")
    } catch let error as RecipeValidationError {
        switch error {
        case .invalidInput(let name, _):
            #expect(name == "tag")
        default:
            Issue.record("Expected .invalidInput, got \(error.localizedDescription)")
        }
    } catch {
        Issue.record("Expected RecipeValidationError, got \(error.localizedDescription)")
    }
}

private func makeRecipe(id: String, title: String, inputs: [RecipeInput] = [], steps: [RecipeStep]) -> Recipe {
    Recipe(id: id, title: title, inputs: inputs, steps: steps)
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

private func makeInput(
    name: String,
    type: RecipeInputType = .string,
    required: Bool = false,
    defaultValue: String? = nil,
    options: [String] = []
) -> RecipeInput {
    RecipeInput(name: name, type: type, required: required, defaultValue: defaultValue, options: options)
}
