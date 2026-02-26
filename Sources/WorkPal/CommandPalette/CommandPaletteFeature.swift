import Foundation

final class CommandPaletteFeature {
    private let controller: CommandPaletteController

    init(controller: CommandPaletteController = CommandPaletteController()) {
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

    func close() {
        controller.close()
    }

    var isVisible: Bool {
        controller.isVisible
    }
}
