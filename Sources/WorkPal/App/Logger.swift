import Foundation

enum LogLevel: String {
    case debug = "DEBUG"
    case info = "INFO"
    case warning = "WARN"
    case error = "ERROR"
}

enum Log {
    private static let formatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    static func debug(_ message: String, module: String) {
        write(.debug, message: message, module: module)
    }

    static func info(_ message: String, module: String) {
        write(.info, message: message, module: module)
    }

    static func warn(_ message: String, module: String) {
        write(.warning, message: message, module: module)
    }

    static func error(_ message: String, module: String) {
        write(.error, message: message, module: module)
    }

    private static func write(_ level: LogLevel, message: String, module: String) {
        let ts = formatter.string(from: Date())
        print("[\(ts)] [\(level.rawValue)] [\(module)] \(message)")
        fflush(stdout) // a log file must be current even when stdout is not a terminal
    }
}
