import AppKit

/// Command palette controller using the modular display system.
final class DisplayBasedCommandPaletteController: NSObject {
    // MARK: - Properties

    private var composer: DefaultDisplayComposer!
    private var adapter: RecipeSearchDisplayAdapter!
    private var viewSwitcher: ViewSwitcher!
    private var panel: NSPanel?
    private var eventMonitor: Any?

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
        viewSwitcher = ViewSwitcher(composer: composer)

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
        }

        applyMode(.collapsed, animated: false)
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

        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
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

        panel.contentView = composer.rootView

        if let container = panel.contentView {
            GlowEffects.applyAnimatedTriColorGlow(to: container, cornerRadius: 14, style: .subtle)
        }

        // Store event monitor to prevent garbage collection
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return event }

            if event.modifierFlags.contains(.command) {
                switch event.charactersIgnoringModifiers {
                case "1":
                    print("[Display] Cmd+1: switching to LIST")
                    self.composer.switchView(to: .list)
                    return nil
                case "2":
                    print("[Display] Cmd+2: switching to GALLERY")
                    self.composer.switchView(to: .gallery)
                    return nil
                case "3":
                    print("[Display] Cmd+3: switching to TABLE")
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
