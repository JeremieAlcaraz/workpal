import Foundation

/// Feature wrapper for DisplayBasedCommandPaletteController.
///
/// Use this to test the new modular display system.
final class DisplayCommandPaletteFeature {
    private let controller: DisplayBasedCommandPaletteController

    init(controller: DisplayBasedCommandPaletteController = DisplayBasedCommandPaletteController()) {
        self.controller = controller
    }

    func setup() {
        controller.setup()
    }

    func setRecipes(_ recipes: [Recipe]) {
        controller.setRecipes(recipes)
    }

    func toggle() {
        controller.toggle()
    }

    func openForTesting(query: String = "viewlab", viewMode: ViewMode? = nil) {
        controller.openForTesting(query: query, viewMode: viewMode)
    }

    func close() {
        controller.close()
    }

    var isVisible: Bool {
        controller.isVisible
    }
}
