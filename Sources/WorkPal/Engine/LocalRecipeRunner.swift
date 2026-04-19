import Foundation

final class LocalRecipeRunner {
    private let executors: [any StepExecutor]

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
                try executeStep(step, context: context)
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

}
