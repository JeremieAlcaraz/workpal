import Foundation

final class LocalRecipeRunner {
    private let shellExecutor = ShellStepExecutor()
    private let httpExecutor = HTTPStepExecutor()
    private let openExecutor = OpenStepExecutor()
    private let notifyExecutor = NotifyStepExecutor()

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
        switch step.run {
        case "local.shell":
            guard shellExecutor.canExecute(step: step) else {
                throw EngineError.unsupportedStep(step.run)
            }
            try shellExecutor.execute(step: step, context: context)
        case "local.open":
            guard openExecutor.canExecute(step: step) else {
                throw EngineError.unsupportedStep(step.run)
            }
            try openExecutor.execute(step: step, context: context)
        case "local.notify":
            guard notifyExecutor.canExecute(step: step) else {
                throw EngineError.unsupportedStep(step.run)
            }
            try notifyExecutor.execute(step: step, context: context)
        case "local.http":
            guard httpExecutor.canExecute(step: step) else {
                throw EngineError.unsupportedStep(step.run)
            }
            try httpExecutor.execute(step: step, context: context)
        default:
            throw EngineError.unsupportedStep(step.run)
        }
    }

}
