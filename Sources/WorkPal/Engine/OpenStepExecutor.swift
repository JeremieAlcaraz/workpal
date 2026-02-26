import AppKit
import Foundation

struct OpenStepExecutor: StepExecutor {
    func canExecute(step: RecipeStep) -> Bool {
        step.run == "local.open"
    }

    func execute(step: RecipeStep, context: ExecutionContext) throws {
        guard let target = step.target, !target.isEmpty else {
            throw EngineError.invalidStep("local.open requires `target`")
        }

        if let url = URL(string: target), let scheme = url.scheme, !scheme.isEmpty {
            NSWorkspace.shared.open(url)
            return
        }

        let fileURL = URL(fileURLWithPath: target)
        guard NSWorkspace.shared.open(fileURL) else {
            throw EngineError.openFailed(target)
        }
    }
}
