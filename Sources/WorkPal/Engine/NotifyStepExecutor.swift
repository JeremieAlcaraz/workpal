import Foundation

struct NotifyStepExecutor: StepExecutor {
    func canExecute(step: RecipeStep) -> Bool {
        step.run == "local.notify"
    }

    // Uses osascript to trigger a user-visible macOS notification.
    func execute(step: RecipeStep, context: ExecutionContext) throws {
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
