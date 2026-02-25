import AppKit

final class CommandPaletteController {
    private var panel: NSPanel?
    private var input: LauncherInputField?
    private var recipeListView: RecipeListView?
    private var recipes: [Recipe] = []

    func setup() {
        panel = makePanel()
        recipeListView?.update(recipes: recipes)
    }

    func setRecipes(_ recipes: [Recipe]) {
        self.recipes = recipes
        recipeListView?.update(recipes: recipes)
    }

    func toggle() {
        guard let panel else { return }
        if panel.isVisible {
            close()
        } else {
            open()
        }
    }

    func close() {
        panel?.orderOut(nil)
    }

    var isVisible: Bool {
        panel?.isVisible == true
    }

    private func open() {
        guard let panel else { return }
        NSApp.activate(ignoringOtherApps: true)
        panel.center()
        panel.orderFrontRegardless()
        panel.makeKeyAndOrderFront(nil)
        if let input {
            panel.makeFirstResponder(input)
        }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 760, height: 420),
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        panel.center()
        panel.level = .floating
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = true

        let container = NSView(frame: NSRect(x: 0, y: 0, width: 760, height: 420))
        container.autoresizingMask = [.width, .height]
        container.wantsLayer = true
        container.layer?.backgroundColor = CatppuccinFrappeTheme.mantle.cgColor
        container.layer?.cornerRadius = 14
        container.layer?.cornerCurve = .continuous
        container.layer?.masksToBounds = false
        panel.contentView = container

        let input = LauncherInputField(frame: NSRect(x: 20, y: 372, width: 720, height: 30))
        input.placeholderString = "Type a command..."
        input.isBezeled = false
        input.isBordered = false
        input.drawsBackground = false
        input.appearance = NSAppearance(named: .darkAqua)
        input.focusRingType = .none
        input.textColor = CatppuccinFrappeTheme.text
        input.backgroundColor = .clear
        input.font = NSFont.systemFont(ofSize: 20)
        input.placeholderAttributedString = NSAttributedString(
            string: "Type a command...",
            attributes: [
                .foregroundColor: CatppuccinFrappeTheme.subtext0.withAlphaComponent(0.95),
                .font: NSFont.systemFont(ofSize: 20, weight: .regular)
            ]
        )
        input.onEscape = { [weak self] in
            self?.close()
        }

        let listView = RecipeListView(frame: NSRect(x: 20, y: 20, width: 720, height: 340))
        listView.autoresizingMask = [.width, .height]

        container.addSubview(input)
        container.addSubview(listView)
        panel.makeFirstResponder(input)

        GlowEffects.applyAnimatedTriColorGlow(to: container, cornerRadius: 14, style: .subtle)

        self.input = input
        self.recipeListView = listView
        return panel
    }
}
