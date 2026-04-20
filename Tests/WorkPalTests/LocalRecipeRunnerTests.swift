import Testing
@testable import WorkPal

@Test
func runnerSelectsMatchingExecutor() throws {
    let executor = FakeStepExecutor(supportedRun: "local.fake")
    let runner = LocalRecipeRunner(executors: [executor])
    let step = makeStep(run: "local.fake")

    let resolved = runner.executor(for: step)

    #expect(resolved != nil)
}

@Test
func runnerExecutesMatchingExecutor() throws {
    let executor = FakeStepExecutor(supportedRun: "local.fake")
    let runner = LocalRecipeRunner(executors: [executor])
    let step = makeStep(run: "local.fake")
    let context = ExecutionContext(recipeID: "test.recipe", stepIndex: 1, totalSteps: 1)

    try runner.executeStep(step, context: context)

    #expect(executor.executeCallCount == 1)
}

@Test
func runnerThrowsForUnsupportedStep() throws {
    let runner = LocalRecipeRunner(executors: [])
    let step = makeStep(run: "local.unknown")
    let context = ExecutionContext(recipeID: "test.recipe", stepIndex: 1, totalSteps: 1)

    do {
        try runner.executeStep(step, context: context)
        Issue.record("Expected unsupported step error")
    } catch let error as EngineError {
        switch error {
        case .unsupportedStep(let run):
            #expect(run == "local.unknown")
        default:
            Issue.record("Expected .unsupportedStep, got \(error.localizedDescription)")
        }
    } catch {
        Issue.record("Expected EngineError, got \(error.localizedDescription)")
    }
}

@Test
func executionContextCarriesInputValues() throws {
    let executor = FakeStepExecutor(supportedRun: "local.fake")
    let runner = LocalRecipeRunner(executors: [executor])
    let context = ExecutionContext(
        recipeID: "test.recipe",
        stepIndex: 1,
        totalSteps: 1,
        inputValues: ["tag": "sport", "scope": "today"]
    )

    try runner.executeStep(makeStep(run: "local.fake"), context: context)

    #expect(executor.lastContext?.inputValues["tag"] == "sport")
    #expect(executor.lastContext?.inputValues["scope"] == "today")
}

@Test
func runnerRendersStepPayloadWithInputValues() throws {
    let runner = LocalRecipeRunner(executors: [])
    let step = RecipeStep(
        run: "local.open",
        cmd: ["echo", "{{tag}}"],
        cwd: "/tmp/{{scope}}",
        timeoutMs: 5000,
        method: "GET",
        url: "https://api.test/{{scope}}",
        headers: ["X-Tag": "{{tag}}"],
        json: ["tag": "{{urlencode:tag}}"],
        target: "https://memos.example.com/?filter=tagSearch%3A{{urlencode:tag}}",
        title: "Open {{tag}}",
        body: "Scope={{scope}}"
    )

    let rendered = try runner.renderStepPayload(step, inputValues: ["tag": "sport & santé", "scope": "today"])

    #expect(rendered.cmd?[1] == "sport & santé")
    #expect(rendered.cwd == "/tmp/today")
    #expect(rendered.url == "https://api.test/today")
    #expect(rendered.headers?["X-Tag"] == "sport & santé")
    #expect(rendered.json?["tag"] == "sport%20%26%20sant%C3%A9")
    #expect(rendered.target == "https://memos.example.com/?filter=tagSearch%3Asport%20%26%20sant%C3%A9")
    #expect(rendered.title == "Open sport & santé")
    #expect(rendered.body == "Scope=today")
}

@Test
func runnerRendersQJoinTemplateForHybridFilters() throws {
    let runner = LocalRecipeRunner(executors: [])
    let step = RecipeStep(
        run: "local.open",
        cmd: nil,
        cwd: nil,
        timeoutMs: nil,
        method: nil,
        url: nil,
        headers: nil,
        json: nil,
        target: "https://memos.example.com/{{qjoin:?filter=:%2C:displayTime:date|preset:tagSearch:tag}}",
        title: nil,
        body: nil
    )

    let rendered = try runner.renderStepPayload(
        step,
        inputValues: ["preset": "none", "date": "2026-04-15", "tag": "workpal"],
        stepIndex: 1
    )

    #expect(rendered.target == "https://memos.example.com/?filter=displayTime:2026-04-15%2CtagSearch:workpal")
}

@Test
func runnerSurfacesInvalidQJoinAsEngineError() throws {
    let runner = LocalRecipeRunner(executors: [])
    let step = RecipeStep(
        run: "local.open",
        cmd: nil,
        cwd: nil,
        timeoutMs: nil,
        method: nil,
        url: nil,
        headers: nil,
        json: nil,
        target: "https://example.com/{{qjoin:?filter=:%2C:displayTime}}",
        title: nil,
        body: nil
    )

    do {
        _ = try runner.renderStepPayload(step, inputValues: [:], stepIndex: 3)
        Issue.record("Expected invalidTemplate error")
    } catch let error as EngineError {
        switch error {
        case .invalidTemplate(let stepIndex, let detail):
            #expect(stepIndex == 3)
            #expect(detail.contains("invalid placeholder"))
        default:
            Issue.record("Expected .invalidTemplate, got \(error.localizedDescription)")
        }
    } catch {
        Issue.record("Expected EngineError, got \(error.localizedDescription)")
    }
}

@Test
func runnerSurfacesMissingInputAsEngineError() throws {
    let runner = LocalRecipeRunner(executors: [])
    let step = RecipeStep(
        run: "local.open",
        cmd: nil,
        cwd: nil,
        timeoutMs: nil,
        method: nil,
        url: nil,
        headers: nil,
        json: nil,
        target: "https://memos.example.com/?filter=tagSearch%3A{{urlencode:tag}}",
        title: nil,
        body: nil
    )

    do {
        _ = try runner.renderStepPayload(step, inputValues: [:], stepIndex: 2)
        Issue.record("Expected missingRecipeInput error")
    } catch let error as EngineError {
        switch error {
        case .missingRecipeInput(let name, let stepIndex):
            #expect(name == "tag")
            #expect(stepIndex == 2)
        default:
            Issue.record("Expected .missingRecipeInput, got \(error.localizedDescription)")
        }
    } catch {
        Issue.record("Expected EngineError, got \(error.localizedDescription)")
    }
}

private final class FakeStepExecutor: StepExecutor {
    let supportedRun: String
    private(set) var executeCallCount = 0
    private(set) var lastContext: ExecutionContext?

    init(supportedRun: String) {
        self.supportedRun = supportedRun
    }

    func canExecute(step: RecipeStep) -> Bool {
        step.run == supportedRun
    }

    func execute(step: RecipeStep, context: ExecutionContext) throws {
        executeCallCount += 1
        lastContext = context
    }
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
