import Foundation

final class LocalRecipeRunner {
    private let executors: [any StepExecutor]
    private let templateRenderer = TemplateRenderer()

    init(executors: [any StepExecutor] = [
        ShellStepExecutor(),
        HTTPStepExecutor(),
        OpenStepExecutor(),
        NotifyStepExecutor()
    ]) {
        self.executors = executors
    }

    func run(recipe: Recipe, inputValues: [String: String] = [:]) {
        DispatchQueue.global(qos: .userInitiated).async {
            self.runSync(recipe: recipe, inputValues: inputValues)
        }
    }

    private func runSync(recipe: Recipe, inputValues: [String: String] = [:]) {
        Log.info("Running recipe: \(recipe.id)", module: "Engine")

        for (index, step) in recipe.steps.enumerated() {
            let stepIndex = index + 1
            let label = "\(stepIndex)/\(recipe.steps.count)"
            let context = ExecutionContext(
                recipeID: recipe.id,
                stepIndex: stepIndex,
                totalSteps: recipe.steps.count,
                inputValues: inputValues
            )

            do {
                let renderedStep = try renderStepPayload(step, inputValues: inputValues, stepIndex: stepIndex)
                try executeStep(renderedStep, context: context)
                Log.info("Step \(label) succeeded: \(step.run)", module: "Engine")
            } catch {
                Log.error("Step \(label) failed (\(step.run)): \(error.localizedDescription)", module: "Engine")
                return
            }
        }

        Log.info("Recipe finished: \(recipe.id)", module: "Engine")
    }

    func executeStep(_ step: RecipeStep, context: ExecutionContext) throws {
        // Resolver keeps step dispatch centralized and extensible.
        guard let executor = executor(for: step) else {
            throw EngineError.unsupportedStep(step.run)
        }
        try executor.execute(step: step, context: context)
    }

    func executor(for step: RecipeStep) -> (any StepExecutor)? {
        executors.first(where: { $0.canExecute(step: step) })
    }

    func renderStepPayload(_ step: RecipeStep, inputValues: [String: String], stepIndex: Int = 0) throws -> RecipeStep {
        do {
            return RecipeStep(
                run: step.run,
                cmd: try step.cmd.map { try $0.map { try templateRenderer.render($0, with: inputValues) } },
                cwd: try renderOptional(step.cwd, with: inputValues),
                timeoutMs: step.timeoutMs,
                method: try renderOptional(step.method, with: inputValues),
                url: try renderOptional(step.url, with: inputValues),
                headers: try step.headers.map { try renderDictionary($0, with: inputValues) },
                json: try step.json.map { try renderDictionary($0, with: inputValues) },
                target: try renderOptional(step.target, with: inputValues),
                title: try renderOptional(step.title, with: inputValues),
                body: try renderOptional(step.body, with: inputValues)
            )
        } catch let templateError as TemplateRenderError {
            throw mapTemplateError(templateError, stepIndex: stepIndex)
        }
    }

    private func mapTemplateError(_ error: TemplateRenderError, stepIndex: Int) -> EngineError {
        switch error {
        case .missingValue(let name):
            return .missingRecipeInput(name: name, stepIndex: stepIndex)
        case .invalidPlaceholder(let placeholder):
            return .invalidTemplate(stepIndex: stepIndex, detail: "invalid placeholder `\(placeholder)`")
        case .encodingFailed(let value):
            return .invalidTemplate(stepIndex: stepIndex, detail: "failed to URL-encode value `\(value)`")
        }
    }

    private func renderOptional(_ value: String?, with inputValues: [String: String]) throws -> String? {
        guard let value else { return nil }
        return try templateRenderer.render(value, with: inputValues)
    }

    private func renderDictionary(_ value: [String: String], with inputValues: [String: String]) throws -> [String: String] {
        var rendered: [String: String] = [:]
        for (key, item) in value {
            let renderedKey = try templateRenderer.render(key, with: inputValues)
            let renderedValue = try templateRenderer.render(item, with: inputValues)
            rendered[renderedKey] = renderedValue
        }
        return rendered
    }

}
