import Foundation

final class LocalRecipeRunner {
    private let executors: [any StepExecutor] = [
        ShellStepExecutor(),
        HTTPStepExecutor(),
        OpenStepExecutor(),
        NotifyStepExecutor()
    ]

    func run(recipe: Recipe) {
        DispatchQueue.global(qos: .userInitiated).async {
            self.runSync(recipe: recipe)
        }
    }

    private func runSync(recipe: Recipe) {
        Log.info("Running recipe: \(recipe.id)", module: "Engine")

        for (index, step) in recipe.steps.enumerated() {
            let stepIndex = index + 1
            let label = "\(stepIndex)/\(recipe.steps.count)"
            let context = ExecutionContext(
                recipeID: recipe.id,
                stepIndex: stepIndex,
                totalSteps: recipe.steps.count
            )

            do {
                try runStep(step, context: context)
                Log.info("Step \(label) succeeded: \(step.run)", module: "Engine")
            } catch {
                Log.error("Step \(label) failed (\(step.run)): \(error.localizedDescription)", module: "Engine")
                return
            }
        }

        Log.info("Recipe finished: \(recipe.id)", module: "Engine")
    }

    private func runStep(_ step: RecipeStep, context: ExecutionContext) throws {
        // Resolver keeps step dispatch centralized and extensible.
        guard let executor = executors.first(where: { $0.canExecute(step: step) }) else {
            throw EngineError.unsupportedStep(step.run)
        }
        try executor.execute(step: step, context: context)
    }

}
