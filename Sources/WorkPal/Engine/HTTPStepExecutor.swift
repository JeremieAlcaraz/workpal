import Foundation

struct HTTPStepExecutor: StepExecutor {
    func canExecute(step: RecipeStep) -> Bool {
        step.run == "local.http"
    }

    // Executes HTTP requests synchronously for the current runner flow.
    func execute(step: RecipeStep, context: ExecutionContext) throws {
        guard let rawURL = step.url, let url = URL(string: rawURL) else {
            throw EngineError.invalidStep("local.http requires valid `url`")
        }

        var request = URLRequest(url: url)
        request.httpMethod = (step.method ?? "GET").uppercased()
        request.timeoutInterval = TimeInterval(step.timeoutMs ?? context.defaultTimeoutMs) / 1000.0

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
}
