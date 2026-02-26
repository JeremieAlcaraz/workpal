import AppKit
import Foundation

final class LocalRecipeRunner {
    private let shellExecutor = ShellStepExecutor()
    private let httpExecutor = HTTPStepExecutor()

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
            try runOpen(step)
        case "local.notify":
            try runNotify(step)
        case "local.http":
            guard httpExecutor.canExecute(step: step) else {
                throw EngineError.unsupportedStep(step.run)
            }
            try httpExecutor.execute(step: step, context: context)
        default:
            throw EngineError.unsupportedStep(step.run)
        }
    }

    private func runOpen(_ step: RecipeStep) throws {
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

    private func runNotify(_ step: RecipeStep) throws {
        let title = step.title ?? "WorkPal"
        let body = step.body ?? ""

        let script = "display notification \"\(escapedAppleScript(body))\" with title \"\(escapedAppleScript(title))\""
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]
        try process.run()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            throw EngineError.notifyFailed(Int(process.terminationStatus))
        }
    }

    private func escapedAppleScript(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }
}
