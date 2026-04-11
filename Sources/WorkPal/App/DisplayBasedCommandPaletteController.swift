import AppKit

/// Custom NSPanel that handles keyboard shortcuts.
final class CommandPalettePanel: NSPanel {
    var onCmdNumber: ((Int) -> Void)?

    override func keyDown(with event: NSEvent) {
        if event.modifierFlags.contains(.command) {
            switch event.charactersIgnoringModifiers {
            case "1":
                onCmdNumber?(1)
                return
            case "2":
                onCmdNumber?(2)
                return
            case "3":
                onCmdNumber?(3)
                return
            default:
                break
            }
        }
        super.keyDown(with: event)
    }
}

/// Command palette controller using the modular display system.
final class DisplayBasedCommandPaletteController: NSObject {
    // MARK: - Properties

    private var composer: DefaultDisplayComposer!
    private var adapter: RecipeSearchDisplayAdapter!
    private var panel: CommandPalettePanel?

    private let compactWidth: CGFloat = 760
    private let compactHeight: CGFloat = 80
    private let expandedWidth: CGFloat = 760
    private let expandedHeight: CGFloat = 420

    private var displayMode: DisplayMode = .collapsed
    private let recipeRunner = LocalRecipeRunner()

    // MARK: - Init

    override init() {
        super.init()
        composer = ComposerFactory.search(initialMode: .list)
        adapter = RecipeSearchDisplayAdapter()

        composer.onItemSelected = { [weak self] item in
            guard let displayItem = item as? DisplayItem else { return }
            if let recipe = self?.adapter?.recipe(for: displayItem) {
                self?.executeRecipe(recipe)
            }
        }
    }

    // MARK: - Public API

    func setup() {
        panel = makePanel()

        if let layout = composer.layout as? SearchLayoutView {
            // Navigation panel callbacks
            layout.onSearchTextChanged = { [weak self] query in
                self?.applyFilter(query: query)
            }
            layout.onSourceSelected = { [weak self] source in
                self?.adapter?.filterBySource(source)
                if let items = self?.adapter?.displayItems {
                    self?.composer.pushContent(items)
                }
            }
            layout.onFilterToggled = { [weak self] filter, enabled in
                if filter == "Safe Only" {
                    self?.adapter?.showSafeOnly(enabled)
                    if let items = self?.adapter?.displayItems {
                        self?.composer.pushContent(items)
                    }
                }
            }
            // Add view mode buttons to navigation panel
            layout.addViewModeButtons(to: composer)
        }

        // Load sample recipes for showcase mode
        loadSampleRecipes()

        applyMode(.collapsed, animated: false)
    }

    private func loadSampleRecipes() {
        let samples = [
            createRecipe(id: "1", title: "Display Showcase", desc: "Open display system showcase", tags: ["display"], risk: .safe),
            createRecipe(id: "2", title: "List View", desc: "Switch to list view", tags: ["view"], risk: .safe),
            createRecipe(id: "3", title: "Gallery View", desc: "Switch to gallery view", tags: ["view"], risk: .safe),
            createRecipe(id: "4", title: "Table View", desc: "Switch to table view", tags: ["view"], risk: .safe),
        ]
        adapter.loadRecipes(samples)
        if let layout = composer.layout as? SearchLayoutView {
            layout.setSources(["All", "Display", "View"])
            layout.setFilters(["Safe Only"])
        }
    }

    private func createRecipe(id: String, title: String, desc: String, tags: [String], risk: RecipeRisk) -> Recipe {
        Recipe(
            id: "demo.\(id)",
            title: title,
            description: desc,
            keywords: tags,
            tags: tags,
            enabled: true,
            risk: risk,
            inputs: [],
            steps: [RecipeStep(run: "local.notify", cmd: nil, cwd: nil, timeoutMs: nil, method: nil, url: nil, headers: nil, json: nil, target: nil, title: title, body: desc)]
        )
    }

    func setRecipes(_ recipes: [Recipe]) {
        adapter?.loadRecipes(recipes)
        if let layout = composer.layout as? SearchLayoutView {
            layout.setSources(adapter?.availableSources ?? [])
            layout.setFilters(["Enabled", "Safe Only"])
        }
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
        if let layout = composer.layout as? SearchLayoutView {
            layout.clearSearch()
        }
        adapter?.search(query: "")
        composer.clearContent()
        panel?.orderOut(nil)
    }

    var isVisible: Bool {
        panel?.isVisible == true
    }

    // MARK: - Private

    private func open() {
        guard let panel else { return }
        if !NSApp.isActive {
            NSApp.activate(ignoringOtherApps: true)
        }
        panel.makeKeyAndOrderFront(nil)
        if let layout = composer.layout as? SearchLayoutView {
            layout.focusSearch()
        }
    }

    private func makePanel() -> CommandPalettePanel {
        let panel = CommandPalettePanel(
            contentRect: NSRect(x: 0, y: 0, width: compactWidth, height: compactHeight),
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

        // Handle Cmd+1/2/3
        panel.onCmdNumber = { [weak self] num in
            print("[Display] Cmd+\(num): switching view")
            switch num {
            case 1:
                self?.composer.switchView(to: .list)
            case 2:
                self?.composer.switchView(to: .gallery)
            case 3:
                self?.composer.switchView(to: .table)
            default:
                break
            }
        }

        // Create content view
        let contentView = composer.rootView
        panel.contentView = contentView

        // Add glow effect
        GlowEffects.applyAnimatedTriColorGlow(to: contentView, cornerRadius: 14, style: .subtle)

        return panel
    }

    private func applyFilter(query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.isEmpty {
            composer.clearContent()
            applyMode(.collapsed, animated: true)
        } else {
            _ = adapter?.search(query: trimmed)
            if let items = adapter?.displayItems {
                composer.pushContent(items)
            }
            applyMode(.expanded, animated: true)
        }
    }

    private func executeRecipe(_ recipe: Recipe) {
        close()
        recipeRunner.run(recipe: recipe)
    }

    // MARK: - Display Mode

    private enum DisplayMode {
        case collapsed
        case expanded
    }

    private func applyMode(_ mode: DisplayMode, animated: Bool) {
        guard let panel else { return }
        let modeChanged = displayMode != mode
        displayMode = mode

        let targetWidth = (mode == .collapsed) ? compactWidth : expandedWidth
        let targetHeight = (mode == .collapsed) ? compactHeight : expandedHeight

        if modeChanged {
            var frame = panel.frame
            let deltaW = targetWidth - frame.width
            let deltaH = targetHeight - frame.height

            frame.origin.x -= deltaW / 2
            frame.origin.y -= deltaH
            frame.size.width = targetWidth
            frame.size.height = targetHeight

            panel.setFrame(frame, display: true, animate: false)
        }
    }
}
