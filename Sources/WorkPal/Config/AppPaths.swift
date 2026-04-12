import Foundation

enum AppPathsError: Error, LocalizedError {
    case homeDirectoryNotFound

    var errorDescription: String? {
        switch self {
        case .homeDirectoryNotFound:
            return "Unable to resolve home directory for XDG paths."
        }
    }
}

struct AppPaths {
    let configDir: URL
    let dataDir: URL
    let cacheDir: URL
    let recipesDir: URL

    static func resolve(environment: [String: String] = ProcessInfo.processInfo.environment) throws -> AppPaths {
        guard let home = FileManager.default.homeDirectoryForCurrentUser.path.removingPercentEncoding else {
            throw AppPathsError.homeDirectoryNotFound
        }

        let configRoot = environment["XDG_CONFIG_HOME"] ?? "\(home)/.config"
        let dataRoot = environment["XDG_DATA_HOME"] ?? "\(home)/.local/share"
        let cacheRoot = environment["XDG_CACHE_HOME"] ?? "\(home)/.cache"

        let configDir = URL(fileURLWithPath: configRoot, isDirectory: true).appendingPathComponent("workpal", isDirectory: true)
        let dataDir = URL(fileURLWithPath: dataRoot, isDirectory: true).appendingPathComponent("workpal", isDirectory: true)
        let cacheDir = URL(fileURLWithPath: cacheRoot, isDirectory: true).appendingPathComponent("workpal", isDirectory: true)
        let recipesDir = configDir.appendingPathComponent("recipes.d", isDirectory: true).resolvingSymlinksInPath()

        return AppPaths(configDir: configDir, dataDir: dataDir, cacheDir: cacheDir, recipesDir: recipesDir)
    }

    func ensureDirectoriesExist(fileManager: FileManager = .default) throws {
        try fileManager.createDirectory(at: configDir, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: dataDir, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: recipesDir, withIntermediateDirectories: true)
    }
}
