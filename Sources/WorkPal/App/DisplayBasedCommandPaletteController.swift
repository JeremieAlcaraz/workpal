import AppKit
import Carbon

/// Custom NSPanel that handles keyboard shortcuts.
final class CommandPalettePanel: NSPanel {
    var onCmdNumber: ((Int) -> Void)?
    var onToggleSidebar: (() -> Void)?
    var onToggleLayout: (() -> Void)?
    var onCycleView: (() -> Void)?

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if handleShortcut(event) {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override func keyDown(with event: NSEvent) {
        if handleShortcut(event) {
            return
        }
        super.keyDown(with: event)
    }

    private func handleShortcut(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .shift])

        if flags == [.command] {
            switch event.keyCode {
            case UInt16(kVK_ANSI_1):
                onCmdNumber?(1)
                return true
            case UInt16(kVK_ANSI_2):
                onCmdNumber?(2)
                return true
            case UInt16(kVK_ANSI_3):
                onCmdNumber?(3)
                return true
            default:
                break
            }
        }

        if flags == [.command, .shift] {
            switch event.keyCode {
            case UInt16(kVK_ANSI_B):
                onToggleSidebar?()
                return true
            case UInt16(kVK_ANSI_V):
                onCycleView?()
                return true
            case UInt16(kVK_ANSI_L):
                onToggleLayout?()
                return true
            default:
                break
            }

            // fallback by character for non-standard layouts
            let c = event.charactersIgnoringModifiers?.lowercased()
            if c == "b" {
                onToggleSidebar?()
                return true
            }
            if c == "v" {
                onCycleView?()
                return true
            }
            if c == "l" {
                onToggleLayout?()
                return true
            }
        }

        return false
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
    private let browserExpandedWidth: CGFloat = 960
    private let browserExpandedHeight: CGFloat = 500

    private var displayMode: DisplayMode = .collapsed
    private var hasExternalRecipes = false
    private var sidebarHidden = true
    private var useBrowserLayout = false
    private let recipeRunner = LocalRecipeRunner()
    private var argumentsPanel: RecipeArgumentsPanelView?
    private var argumentsPanelVisible = false
    private var argumentsPanelTopConstraint: NSLayoutConstraint?
    private var argumentsPanelLeadingConstraint: NSLayoutConstraint?
    private var argumentsPanelTrailingConstraint: NSLayoutConstraint?
    private var argumentsPanelBottomConstraint: NSLayoutConstraint?
    private var stablePaletteOriginX: CGFloat?

    // MARK: - Init

    override init() {
        super.init()
        composer = ComposerFactory.search(initialMode: .list)
        adapter = RecipeSearchDisplayAdapter()
        wireComposer()
    }

    // MARK: - Public API

    func setup() {
        panel = makePanel()
        print("[Display] Panel created")

        if let layout = composer.layout as? SearchableLayoutProtocol {
            layout.onSearchTextChanged = { [weak self] query in
                self?.applyFilter(query: query)
            }
            layout.onMoveSelection = { [weak self] delta in
                self?.composer.moveSelection(delta: delta)
                self?.autoFocusArgumentsForSelectedRecipeIfNeeded()
            }
            layout.onActivateSelection = { [weak self] in
                self?.composer.activateSelection()
            }
            layout.onEscapeRequested = { [weak self] in
                guard let self else { return }
                if self.argumentsPanelVisible {
                    self.hideArgumentsPanel()
                    self.focusSearchLine()
                    return
                }
                self.close()
            }
            layout.onTabRequested = { [weak self] in
                guard let self else { return }
                if self.argumentsPanelVisible {
                    self.argumentsPanel?.focusFirstField()
                } else {
                    self.openArgumentsPanelForSelectedRecipe()
                }
            }
            layout.onBackTabRequested = { [weak self] in
                self?.hideArgumentsPanel()
                self?.focusSearchLine()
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
            layout.addViewModeButtons(to: composer)
            print("[Display] Layout configured: \(type(of: layout))")
        }

        if !hasExternalRecipes {
            loadSampleRecipes()
        }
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
        if let layout = composer.layout as? SearchableLayoutProtocol {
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
        hasExternalRecipes = !recipes.isEmpty
        adapter?.loadRecipes(recipes)
        if let layout = composer.layout as? SearchableLayoutProtocol {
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

    func openForTesting(query: String = "viewlab", viewMode: ViewMode? = nil) {
        open()
        if let layout = composer.layout as? SearchableLayoutProtocol {
            layout.setSearchText(query)
        }
        applyFilter(query: query)
        if let viewMode {
            composer.switchView(to: viewMode)
        }
    }

    func close() {
        if let layout = composer.layout as? SearchableLayoutProtocol {
            layout.clearSearch()
        }
        adapter?.search(query: "")
        composer.clearContent()
        hideArgumentsPanel()
        applyMode(.collapsed, animated: false)
        panel?.orderOut(nil)
        stablePaletteOriginX = nil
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
        if stablePaletteOriginX == nil {
            stablePaletteOriginX = panel.frame.minX
        }
        panel.contentView?.layoutSubtreeIfNeeded()
        if let layout = composer.layout as? SearchableLayoutProtocol {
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

        // Handle Cmd+1/2/3 + sidebar/view shortcuts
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
        panel.onToggleSidebar = { [weak self] in
            self?.toggleSidebar()
        }
        panel.onToggleLayout = { [weak self] in
            self?.toggleLayout()
        }
        panel.onCycleView = { [weak self] in
            self?.cycleView()
        }

        // Create host view and embed display root view
        let hostView = NSView()
        hostView.translatesAutoresizingMaskIntoConstraints = false
        hostView.wantsLayer = true

        let rootView = composer.rootView
        rootView.translatesAutoresizingMaskIntoConstraints = false
        hostView.addSubview(rootView)

        let argumentsPanel = RecipeArgumentsPanelView()
        argumentsPanel.translatesAutoresizingMaskIntoConstraints = false
        argumentsPanel.isHidden = true
        argumentsPanel.onSubmit = { [weak self] values in
            self?.executeSelectedRecipeWith(values: values)
        }
        argumentsPanel.onCancel = { [weak self] in
            self?.hideArgumentsPanel()
            self?.focusSearchLine()
        }
        argumentsPanel.onBackTabFromFirstField = { [weak self] in
            self?.hideArgumentsPanel()
            self?.focusSearchLine()
        }
        argumentsPanel.onMoveSelectionRequested = { [weak self] delta in
            self?.moveSelectionFromArguments(delta: delta)
        }
        hostView.addSubview(argumentsPanel)
        self.argumentsPanel = argumentsPanel

        let argumentsTop = argumentsPanel.topAnchor.constraint(equalTo: hostView.topAnchor, constant: 220)
        let argumentsLeading = argumentsPanel.leadingAnchor.constraint(equalTo: hostView.leadingAnchor, constant: 14)
        let argumentsTrailing = argumentsPanel.trailingAnchor.constraint(equalTo: hostView.trailingAnchor, constant: -14)
        let argumentsBottom = argumentsPanel.bottomAnchor.constraint(lessThanOrEqualTo: hostView.bottomAnchor, constant: -8)
        argumentsTop.isActive = false
        argumentsLeading.isActive = false
        argumentsTrailing.isActive = false
        argumentsBottom.isActive = false
        self.argumentsPanelTopConstraint = argumentsTop
        self.argumentsPanelLeadingConstraint = argumentsLeading
        self.argumentsPanelTrailingConstraint = argumentsTrailing
        self.argumentsPanelBottomConstraint = argumentsBottom

        NSLayoutConstraint.activate([
            rootView.topAnchor.constraint(equalTo: hostView.topAnchor),
            rootView.leadingAnchor.constraint(equalTo: hostView.leadingAnchor),
            rootView.trailingAnchor.constraint(equalTo: hostView.trailingAnchor),
            rootView.bottomAnchor.constraint(equalTo: hostView.bottomAnchor)
        ])

        panel.contentView = hostView
        print("[Display] contentView set to panel")

        GlowEffects.applyAnimatedTriColorGlow(to: rootView, cornerRadius: 14, style: .subtle)

        return panel
    }

    private func applyFilter(query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if stablePaletteOriginX == nil {
            stablePaletteOriginX = panel?.frame.minX
        }
        let stableOriginX = stablePaletteOriginX ?? panel?.frame.origin.x

        if trimmed.isEmpty {
            composer.clearContent()
            hideArgumentsPanel()
            applyMode(.collapsed, animated: true)
        } else {
            _ = adapter?.search(query: trimmed)
            if let items = adapter?.displayItems {
                composer.pushContent(items)
            }
            applyMode(.expanded, animated: true)
        }

        if let stableOriginX, let panel {
            self.stablePaletteOriginX = stableOriginX
            let isCompact = displayMode == .collapsed
            let isBrowser = composer.layout is BrowserLayoutView
            let expectedWidth = isCompact ? compactWidth : (isBrowser ? browserExpandedWidth : expandedWidth)
            let expectedHeight = isCompact ? compactHeight : (isBrowser ? browserExpandedHeight : expandedHeight)
            normalizePanelFrame(width: expectedWidth, height: expectedHeight, panel: panel)
        }
    }

    private func executeRecipe(_ recipe: Recipe, inputValues: [String: String] = [:]) {
        let resolvedInputValues = resolveInputValues(for: recipe, overrides: inputValues)
        close()
        recipeRunner.run(recipe: recipe, inputValues: resolvedInputValues)
    }

    private func toggleSidebar() {
        sidebarHidden.toggle()
        if let layout = composer.layout as? SearchLayoutView {
            layout.setSidebarHidden(sidebarHidden)
        }
    }

    private func cycleView() {
        let next: ViewMode
        switch composer.currentViewMode {
        case .list:
            next = .gallery
        case .gallery:
            next = .table
        case .table:
            next = .list
        }
        composer.switchView(to: next)
    }

    // MARK: - Display Mode

    private enum DisplayMode {
        case collapsed
        case expanded
    }

    private func applyMode(_ mode: DisplayMode, animated: Bool) {
        guard let panel else { return }
        displayMode = mode

        let isCompact = mode == .collapsed
        if let layout = composer.layout as? SearchableLayoutProtocol {
            layout.setCompactMode(isCompact)
        }
        if let layout = composer.layout as? SearchLayoutView {
            layout.setSidebarHidden(sidebarHidden)
        }

        let isBrowser = composer.layout is BrowserLayoutView
        let targetWidth = isCompact ? compactWidth : (isBrowser ? browserExpandedWidth : expandedWidth)
        let targetHeight = isCompact ? compactHeight : (isBrowser ? browserExpandedHeight : expandedHeight)

        // Always normalize frame size to target dimensions to prevent cumulative
        // growth caused by intermediate layout passes.
        normalizePanelFrame(width: targetWidth, height: targetHeight, panel: panel)

        if argumentsPanelVisible {
            positionArgumentsPanelInline()
        }
    }

    // MARK: - Composer wiring

    private func wireComposer() {
        composer.onItemSelected = { [weak self] item in
            guard let displayItem = item as? DisplayItem else { return }
            if let recipe = self?.adapter?.recipe(for: displayItem) {
                self?.executeRecipe(recipe)
            }
        }
        composer.onPreviewRequested = { [weak self] item in
            guard let self,
                  let displayItem = item as? DisplayItem else { return }

            self.syncArgumentsPanel(for: displayItem.recipe)

            if let browserLayout = self.composer.layout as? BrowserLayoutView {
                let content = self.adapter?.previewContent(for: displayItem) ?? ""
                browserLayout.showDetail(title: displayItem.displayTitle, content: content)
            }
        }
    }

    private func selectedRecipe() -> Recipe? {
        guard let displayItem = composer.selectedItem as? DisplayItem else { return nil }
        return adapter.recipe(for: displayItem)
    }

    private func openArgumentsPanelForSelectedRecipe() {
        guard let recipe = selectedRecipe(), !recipe.inputs.isEmpty else {
            NSSound.beep()
            return
        }
        argumentsPanelVisible = true
        argumentsPanel?.setPresentationStyle(.inline)
        argumentsPanelLeadingConstraint?.isActive = true
        argumentsPanelTrailingConstraint?.isActive = true
        argumentsPanelTopConstraint?.isActive = true
        argumentsPanelBottomConstraint?.isActive = true
        argumentsPanel?.configure(for: recipe)
        argumentsPanel?.isHidden = false
        applyMode(.expanded, animated: false)
        positionArgumentsPanelInline()
        DispatchQueue.main.async { [weak self] in
            self?.positionArgumentsPanelInline()
        }
        argumentsPanel?.focusFirstField()
    }

    private func syncArgumentsPanel(for recipe: Recipe) {
        guard !recipe.inputs.isEmpty else {
            hideArgumentsPanel()
            return
        }
        argumentsPanelVisible = true
        argumentsPanel?.setPresentationStyle(.inline)
        argumentsPanelLeadingConstraint?.isActive = true
        argumentsPanelTrailingConstraint?.isActive = true
        argumentsPanelTopConstraint?.isActive = true
        argumentsPanelBottomConstraint?.isActive = true
        argumentsPanel?.configure(for: recipe)
        argumentsPanel?.isHidden = false
        applyMode(.expanded, animated: false)
        positionArgumentsPanelInline()
        DispatchQueue.main.async { [weak self] in
            self?.positionArgumentsPanelInline()
        }
    }

    private func hideArgumentsPanel() {
        argumentsPanelVisible = false
        argumentsPanel?.isHidden = true
        argumentsPanelTopConstraint?.isActive = false
        argumentsPanelLeadingConstraint?.isActive = false
        argumentsPanelTrailingConstraint?.isActive = false
        argumentsPanelBottomConstraint?.isActive = false
    }

    private func positionArgumentsPanelInline() {
        guard argumentsPanelVisible,
              let hostView = panel?.contentView,
              let argsPanel = argumentsPanel else { return }

        let rootView = composer.rootView

        hostView.layoutSubtreeIfNeeded()
        rootView.layoutSubtreeIfNeeded()
        argsPanel.layoutSubtreeIfNeeded()

        let panelHeight = max(44, argsPanel.fittingSize.height)
        let hostHeight = hostView.bounds.height
        let hostWidth = hostView.bounds.width

        if let selectedFrameInRoot = composer.selectedItemFrameInRootView {
            let selectedFrame = rootView.convert(selectedFrameInRoot, to: hostView)

            let desiredY = selectedFrame.midY - (panelHeight / 2)
            let topConstant = max(8, min(hostHeight - panelHeight - 8, hostHeight - (desiredY + panelHeight)))
            argumentsPanelTopConstraint?.constant = topConstant

            // Keep horizontal placement fully deterministic to avoid tiny
            // left/right jitter between layout passes.
            let rightInset: CGFloat = 20
            let targetWidthByInputs: CGFloat
            switch argsPanel.visibleInputCount {
            case 1:
                targetWidthByInputs = 280
            case 2:
                targetWidthByInputs = 440
            default:
                targetWidthByInputs = 600
            }

            let targetPanelWidth = min(hostWidth - 32, targetWidthByInputs)
            let left = max(16, hostWidth - rightInset - targetPanelWidth)

            argumentsPanelLeadingConstraint?.constant = left
            argumentsPanelTrailingConstraint?.constant = -rightInset
            argsPanel.setInlineAvailableWidth(targetPanelWidth)
        } else {
            argumentsPanelTopConstraint?.constant = max(8, hostHeight - panelHeight - 12)
            argumentsPanelLeadingConstraint?.constant = 14
            argumentsPanelTrailingConstraint?.constant = -14
            argsPanel.setInlineAvailableWidth(hostWidth - 28)
        }
    }

    private func autoFocusArgumentsForSelectedRecipeIfNeeded() {
        guard let recipe = selectedRecipe(), !recipe.inputs.isEmpty else { return }
        syncArgumentsPanel(for: recipe)
        argumentsPanel?.focusFirstField()
    }

    private func moveSelectionFromArguments(delta: Int) {
        composer.moveSelection(delta: delta)

        guard let recipe = selectedRecipe(), !recipe.inputs.isEmpty else {
            hideArgumentsPanel()
            focusSearchLine()
            return
        }

        autoFocusArgumentsForSelectedRecipeIfNeeded()
    }

    private func focusSearchLine() {
        if let layout = composer.layout as? SearchableLayoutProtocol {
            layout.focusSearch()
        }
    }

    private func normalizePanelFrame(width: CGFloat, height: CGFloat, panel: NSPanel) {
        var frame = panel.frame
        let topY = frame.maxY

        if stablePaletteOriginX == nil {
            stablePaletteOriginX = frame.minX
        }

        frame.size.width = width
        frame.size.height = height
        frame.origin.x = stablePaletteOriginX ?? frame.minX
        frame.origin.y = topY - height

        panel.setFrame(frame, display: true, animate: false)
        stablePaletteOriginX = frame.minX
    }

    private func executeSelectedRecipeWith(values: [String: String]) {
        guard let recipe = selectedRecipe() else { return }

        let resolved = resolveInputValues(for: recipe, overrides: values)
        let requiredInputs = recipe.inputs.filter { $0.required }

        var hasError = false
        for input in recipe.inputs.prefix(3) {
            argumentsPanel?.setError(for: input.name, message: nil)
        }

        for input in requiredInputs {
            let value = resolved[input.name]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if value.isEmpty {
                argumentsPanel?.setError(for: input.name, message: "Required")
                hasError = true
            }
        }

        if hasError {
            NSSound.beep()
            return
        }

        executeRecipe(recipe, inputValues: resolved)
    }

    private func resolveInputValues(for recipe: Recipe, overrides: [String: String]) -> [String: String] {
        var values: [String: String] = [:]

        for input in recipe.inputs {
            values[input.name] = input.defaultValue ?? ""
        }

        for (key, value) in overrides {
            values[key] = value
        }

        return values
    }

    // MARK: - Layout toggle

    func toggleLayout() {
        print("[Display] toggleLayout called, wasBrowser=\(composer.layout is BrowserLayoutView)")
        let savedRecipes = adapter.recipes
        useBrowserLayout.toggle()
        panel?.orderOut(nil)
        panel = nil
        composer = useBrowserLayout
            ? ComposerFactory.browser(initialMode: .list)
            : ComposerFactory.search(initialMode: .list)
        adapter = RecipeSearchDisplayAdapter()
        wireComposer()
        setup()
        if !savedRecipes.isEmpty {
            setRecipes(savedRecipes)
        }
        open()
        print("[Display] toggleLayout done, isBrowser=\(composer.layout is BrowserLayoutView)")
    }

}
