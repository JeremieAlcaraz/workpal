import AppKit

final class CommandPaletteController {
    private enum PaletteMode {
        case compact
        case expanded
    }

    private let compactWidth: CGFloat = 600
    private let expandedWidth: CGFloat = 760
    private let compactHeight: CGFloat = 80
    private let expandedHeight: CGFloat = 420
    private let horizontalPadding: CGFloat = 20
    private let topPadding: CGFloat = 18
    private let inputHeight: CGFloat = 30
    private let listBottomPadding: CGFloat = 20

    private var panel: NSPanel?
    private var container: NSView?
    private var input: LauncherInputField?
    private var recipeListView: RecipeListView?
    private var inputChangeObserver: NSObjectProtocol?
    private var recipes: [Recipe] = []
    private var filteredRecipes: [Recipe] = []
    private var mode: PaletteMode = .compact

    func setup() {
        panel = makePanel()
        applyMode(.compact, animated: false)
    }

    func setRecipes(_ recipes: [Recipe]) {
        self.recipes = recipes
        applyFilter(with: input?.stringValue ?? "")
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
        applyFilter(with: input?.stringValue ?? "")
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

        let container = NSView(frame: NSRect(x: 0, y: 0, width: compactWidth, height: compactHeight))
        container.autoresizingMask = [.width, .height]
        container.wantsLayer = true
        container.layer?.backgroundColor = CatppuccinFrappeTheme.mantle.cgColor
        container.layer?.cornerRadius = 14
        container.layer?.cornerCurve = .continuous
        container.layer?.masksToBounds = false
        panel.contentView = container

        let input = LauncherInputField(frame: .zero)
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
        input.onArrowDown = { [weak self] in
            self?.focusRecipeListFromInput()
        }

        inputChangeObserver = NotificationCenter.default.addObserver(
            forName: NSControl.textDidChangeNotification,
            object: input,
            queue: .main
        ) { [weak self] _ in
            self?.applyFilter(with: input.stringValue)
        }

        let listView = RecipeListView(frame: .zero)
        listView.autoresizingMask = [.width, .height]
        listView.isHidden = true

        container.addSubview(input)
        container.addSubview(listView)
        panel.makeFirstResponder(input)

        GlowEffects.applyAnimatedTriColorGlow(to: container, cornerRadius: 14, style: .subtle)

        self.container = container
        self.input = input
        self.recipeListView = listView
        return panel
    }

    deinit {
        if let observer = inputChangeObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    private func applyFilter(with rawQuery: String) {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)

        if query.isEmpty {
            filteredRecipes = []
            recipeListView?.update(recipes: [])
            applyMode(.compact, animated: true)
            return
        }

        filteredRecipes = searchRecipes(query: query)
        recipeListView?.update(recipes: filteredRecipes)
        applyMode(.expanded, animated: true)
    }

    private func searchRecipes(query: String) -> [Recipe] {
        let q = query.lowercased()
        let scored = recipes.compactMap { recipe -> (Recipe, Int)? in
            var score = 0
            let title = recipe.title.lowercased()
            let id = recipe.id.lowercased()
            let keywords = recipe.keywords.map { $0.lowercased() }
            let tags = recipe.tags.map { $0.lowercased() }

            if title == q { score += 600 }
            if id == q { score += 550 }
            if title.hasPrefix(q) { score += 400 }
            if id.hasPrefix(q) { score += 320 }
            if title.contains(q) { score += 220 }
            if id.contains(q) { score += 180 }
            if keywords.contains(where: { $0 == q }) { score += 200 }
            if tags.contains(where: { $0 == q }) { score += 140 }
            if keywords.contains(where: { $0.contains(q) }) { score += 120 }
            if tags.contains(where: { $0.contains(q) }) { score += 90 }

            return score > 0 ? (recipe, score) : nil
        }

        return scored
            .sorted {
                if $0.1 == $1.1 {
                    return $0.0.title.localizedCaseInsensitiveCompare($1.0.title) == .orderedAscending
                }
                return $0.1 > $1.1
            }
            .map { $0.0 }
    }

    private func focusRecipeListFromInput() {
        guard mode == .expanded else { return }
        guard !(filteredRecipes.isEmpty) else { return }
        recipeListView?.focusList()
    }

    private func applyMode(_ newMode: PaletteMode, animated: Bool) {
        guard let panel, let container, let input, let listView = recipeListView else { return }
        let modeChanged = mode != newMode
        mode = newMode

        let targetWidth = (newMode == .compact) ? compactWidth : expandedWidth
        let targetHeight = (newMode == .compact) ? compactHeight : expandedHeight
        if modeChanged && (abs(panel.frame.height - targetHeight) > 0.5 || abs(panel.frame.width - targetWidth) > 0.5) {
            var frame = panel.frame
            frame.size.width = targetWidth
            frame.size.height = targetHeight
            panel.setFrame(frame, display: true, animate: false)
            panel.center()
        }

        let containerHeight = container.bounds.height
        let inputY: CGFloat
        if newMode == .compact {
            inputY = (containerHeight - inputHeight) / 2
        } else {
            inputY = containerHeight - topPadding - inputHeight
        }
        input.frame = NSRect(
            x: horizontalPadding,
            y: inputY,
            width: container.bounds.width - 2 * horizontalPadding,
            height: inputHeight
        )

        if newMode == .expanded {
            listView.isHidden = false
            listView.frame = NSRect(
                x: horizontalPadding,
                y: listBottomPadding,
                width: container.bounds.width - 2 * horizontalPadding,
                height: max(0, inputY - listBottomPadding - 10)
            )
        } else {
            listView.isHidden = true
            listView.frame = NSRect.zero
        }
    }
}
