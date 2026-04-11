import AppKit

/// Command palette controller using the modular display system.
///
/// This controller replaces RecipeListView with:
/// - SearchLayoutView for structure
/// - DefaultDisplayComposer for layout-view assembly
/// - RecipeSearchDisplayAdapter for data
final class DisplayBasedCommandPaletteController: NSObject {
    // MARK: - Display System

    private var composer: DefaultDisplayComposer!
    private var adapter: RecipeSearchDisplayAdapter!
    private var viewSwitcher: ViewSwitcher!

    // MARK: - Window

    private var panel: NSPanel?

    // MARK: - Dimensions

    private let compactWidth: CGFloat = 760
    private let compactHeight: CGFloat = 80
    private let expandedWidth: CGFloat = 760
    private let expandedHeight: CGFloat = 420

    // MARK: - State

    private var mode: PaletteMode = .compact
    private var isAnimatingListTransition = false
    private let recipeRunner = LocalRecipeRunner()

    // MARK: - Init

    override init() {
        super.init()
        // Initialize display system eagerly
        composer = ComposerFactory.search(initialMode: .list)
        adapter = RecipeSearchDisplayAdapter()
        viewSwitcher = ViewSwitcher(composer: composer)
        // Wire up callbacks
        composer.onItemSelected = { [weak self] item in
            guard let displayItem = item as? DisplayItem else { return }
            if let recipe = self?.adapter?.recipe(for: displayItem) {
                self?.executeRecipe(recipe)
            }
        }
        composer.onStateChanged = { state in
            print("Content state: \(state)")
        }
    }

    // MARK: - Public API

    func setup() {
        // Create panel
        panel = makePanel()
        // Setup layout callbacks
        if let layout = composer.layout as? SearchLayoutView {
            layout.onSearchTextChanged = { [weak self] query in
                self?.applyFilter(with: query)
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
        }
        applyMode(.compact, animated: false)
    }

    func setRecipes(_ recipes: [Recipe]) {
        adapter?.loadRecipes(recipes)
        // Update nav panel sources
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

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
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

        // Add display root view
        panel.contentView = composer.rootView

        // Add glow effect
        if let container = panel.contentView {
            GlowEffects.applyAnimatedTriColorGlow(to: container, cornerRadius: 14, style: .subtle)
        }

        // Add keyboard monitor for view switching
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return event }

            // Check for Cmd+1/2/3
            if event.modifierFlags.contains(.command) {
                switch event.charactersIgnoringModifiers {
                case "1":
                    self.composer.switchView(to: .list)
                    return nil
                case "2":
                    self.composer.switchView(to: .gallery)
                    return nil
                case "3":
                    self.composer.switchView(to: .table)
                    return nil
                default:
                    break
                }
            }

            return event
        }

        return panel
    }

    private func applyFilter(with query: String) {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmedQuery.isEmpty {
            composer.clearContent()
            applyMode(.compact, animated: true)
        } else {
            _ = adapter?.search(query: trimmedQuery)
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

    private enum PaletteMode {
        case compact
        case expanded
    }

    private func applyMode(_ newMode: PaletteMode, animated: Bool) {
        guard let panel else { return }
        let modeChanged = mode != newMode
        mode = newMode

        let targetWidth = (newMode == .compact) ? compactWidth : expandedWidth
        let targetHeight = (newMode == .compact) ? compactHeight : expandedHeight

        if modeChanged && (abs(panel.frame.height - targetHeight) > 0.5 || abs(panel.frame.width - targetWidth) > 0.5) {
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
