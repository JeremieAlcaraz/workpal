import Foundation

struct ShellStepExecutor: StepExecutor {
    func canExecute(step: RecipeStep) -> Bool {
        step.run == "local.shell"
    }

    // Runs a command without shell interpolation and logs output for diagnostics.
    func execute(step: RecipeStep, context: ExecutionContext) throws {
        guard let cmd = step.cmd, !cmd.isEmpty else {
            throw EngineError.invalidStep("local.shell requires non-empty `cmd`")
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = cmd

        if let cwd = step.cwd, !cwd.isEmpty {
            process.currentDirectoryURL = URL(fileURLWithPath: cwd)
        }

        let out = Pipe()
        let err = Pipe()
        process.standardOutput = out
        process.standardError = err

        try process.run()
        process.waitUntilExit()

        let stdout = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let stderr = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        if !stdout.isEmpty {
            Log.info("shell stdout: \(stdout)", module: "Engine")
        }
        if !stderr.isEmpty {
            Log.warn("shell stderr: \(stderr)", module: "Engine")
        }

        guard process.terminationStatus == 0 else {
            throw EngineError.shellFailed(Int(process.terminationStatus))
        }
    }
}
