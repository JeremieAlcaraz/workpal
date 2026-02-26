import Foundation

protocol StepExecutor {
    func canExecute(step: RecipeStep) -> Bool
    func execute(step: RecipeStep, context: ExecutionContext) throws
}
