import Foundation

struct ExecutionContext {
    let recipeID: String
    let stepIndex: Int
    let totalSteps: Int
    let defaultTimeoutMs: Int
    let startedAt: Date
    let inputValues: [String: String]
    let metadata: [String: String]

    init(
        recipeID: String,
        stepIndex: Int,
        totalSteps: Int,
        defaultTimeoutMs: Int = 5000,
        startedAt: Date = Date(),
        inputValues: [String: String] = [:],
        metadata: [String: String] = [:]
    ) {
        self.recipeID = recipeID
        self.stepIndex = stepIndex
        self.totalSteps = totalSteps
        self.defaultTimeoutMs = defaultTimeoutMs
        self.startedAt = startedAt
        self.inputValues = inputValues
        self.metadata = metadata
    }
}
