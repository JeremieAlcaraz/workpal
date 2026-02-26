import Foundation

enum EngineError: LocalizedError {
    case unsupportedStep(String)
    case invalidStep(String)
    case shellFailed(Int)
    case httpFailed(Int)
    case openFailed(String)
    case notifyFailed(Int)

    var errorDescription: String? {
        switch self {
        case .unsupportedStep(let step):
            return "Unsupported step type: \(step)"
        case .invalidStep(let detail):
            return detail
        case .shellFailed(let code):
            return "Shell step failed with exit code \(code)"
        case .httpFailed(let code):
            return "HTTP step failed with status \(code)"
        case .openFailed(let target):
            return "Failed to open target: \(target)"
        case .notifyFailed(let code):
            return "Notification step failed with exit code \(code)"
        }
    }
}
