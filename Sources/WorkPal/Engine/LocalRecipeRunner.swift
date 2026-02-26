import AppKit
import Foundation

final class LocalRecipeRunner {
    private let shellExecutor = ShellStepExecutor()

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
            try runHTTP(step)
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

    private func runHTTP(_ step: RecipeStep) throws {
        guard let rawURL = step.url, let url = URL(string: rawURL) else {
            throw EngineError.invalidStep("local.http requires valid `url`")
        }

        var request = URLRequest(url: url)
        request.httpMethod = (step.method ?? "GET").uppercased()
        request.timeoutInterval = TimeInterval((step.timeoutMs ?? 5000)) / 1000.0

        step.headers?.forEach { request.setValue($1, forHTTPHeaderField: $0) }
        if let json = step.json {
            request.httpBody = try JSONSerialization.data(withJSONObject: json)
            if request.value(forHTTPHeaderField: "Content-Type") == nil {
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }

        let semaphore = DispatchSemaphore(value: 0)
        var responseError: Error?
        var statusCode: Int = -1

        URLSession.shared.dataTask(with: request) { _, response, error in
            if let error { responseError = error }
            if let http = response as? HTTPURLResponse {
                statusCode = http.statusCode
            }
            semaphore.signal()
        }.resume()

        semaphore.wait()

        if let responseError {
            throw responseError
        }
        guard (200...299).contains(statusCode) else {
            throw EngineError.httpFailed(statusCode)
        }
    }

    private func escapedAppleScript(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }
}
