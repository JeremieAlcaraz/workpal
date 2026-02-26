import Foundation
import Testing
@testable import WorkPal

@Test
func storeLoadsValidRecipeFile() throws {
    let tempDir = try makeTempDirectory()
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let validJSON = """
    {
      "id": "dev.quick-check",
      "title": "Quick Check",
      "steps": [
        { "run": "local.notify", "title": "Done", "body": "OK" }
      ]
    }
    """
    try writeFile(named: "valid.json", content: validJSON, in: tempDir)

    let store = RecipeStore()
    let report = store.loadAll(from: tempDir)

    #expect(report.loadedCount == 1)
    #expect(report.errorCount == 0)
    #expect(store.recipe(id: "dev.quick-check") != nil)
}

@Test
func storeReportsValidationErrorAndSkipsInvalidRecipe() throws {
    let tempDir = try makeTempDirectory()
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let invalidJSON = """
    {
      "id": "",
      "title": "Broken",
      "steps": [
        { "run": "local.notify", "title": "Done" }
      ]
    }
    """
    try writeFile(named: "invalid.json", content: invalidJSON, in: tempDir)

    let store = RecipeStore()
    let report = store.loadAll(from: tempDir)

    #expect(report.loadedCount == 0)
    #expect(report.errorCount == 1)
    #expect(report.errors.first?.contains("invalid.json") == true)
    #expect(store.allRecipes.isEmpty)
}

@Test
func storeLoadsOnlyValidRecipesWhenMixedFilesExist() throws {
    let tempDir = try makeTempDirectory()
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let validJSON = """
    {
      "id": "apps.open-browser",
      "title": "Open Browser",
      "steps": [
        { "run": "local.open", "target": "https://example.com" }
      ]
    }
    """

    let invalidJSON = """
    {
      "id": "dev.bad-shell",
      "title": "Bad Shell",
      "steps": [
        { "run": "local.shell", "cmd": [] }
      ]
    }
    """

    try writeFile(named: "good.json", content: validJSON, in: tempDir)
    try writeFile(named: "bad.json", content: invalidJSON, in: tempDir)

    let store = RecipeStore()
    let report = store.loadAll(from: tempDir)

    #expect(report.loadedCount == 1)
    #expect(report.errorCount == 1)
    #expect(store.recipe(id: "apps.open-browser") != nil)
    #expect(store.recipe(id: "dev.bad-shell") == nil)
}

private func makeTempDirectory() throws -> URL {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

private func writeFile(named filename: String, content: String, in directory: URL) throws {
    let fileURL = directory.appendingPathComponent(filename)
    guard let data = content.data(using: .utf8) else {
        throw NSError(domain: "RecipeStoreTests", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to encode fixture content as UTF-8"])
    }
    try data.write(to: fileURL)
}
