import Foundation

struct ExecutionContext {
    let recipeID: String
    let stepIndex: Int
    let totalSteps: Int
    let defaultTimeoutMs: Int
    let startedAt: Date
    let metadata: [String: String]

    init(
        recipeID: String,
        stepIndex: Int,
        totalSteps: Int,
        defaultTimeoutMs: Int = 5000,
        startedAt: Date = Date(),
        metadata: [String: String] = [:]
    ) {
        self.recipeID = recipeID
        self.stepIndex = stepIndex
        self.totalSteps = totalSteps
        self.defaultTimeoutMs = defaultTimeoutMs
        self.startedAt = startedAt
        self.metadata = metadata
    }
}
