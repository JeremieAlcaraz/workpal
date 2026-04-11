import AppKit

final class CommandPaletteController: NSObject, NSTextFieldDelegate {
    private enum PaletteMode {
        case compact
        case expanded
    }

    private let compactWidth: CGFloat = 760
    private let expandedWidth: CGFloat = 760
    private let compactHeight: CGFloat = 80
    private let expandedHeight: CGFloat = 420
    private let horizontalPadding: CGFloat = 20
    private let topPadding: CGFloat = 25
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
    private var isAnimatingListTransition = false
    private let recipeRunner = LocalRecipeRunner()
    private let searchEngine = RecipeSearchEngine()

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
        input?.stringValue = ""
        applyFilter(with: "")
        panel?.orderOut(nil)
    }

    var isVisible: Bool {
        panel?.isVisible == true
    }

    private func open() {
        guard let panel else { return }
        if !NSApp.isActive {
            NSApp.activate(ignoringOtherApps: true)
        }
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
            self?.moveSelectionFromInput(delta: 1)
        }
        input.onArrowUp = { [weak self] in
            self?.moveSelectionFromInput(delta: -1)
        }
        input.onEnter = { [weak self] in
            self?.executeSelectedRecipe()
        }
        input.delegate = self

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
        listView.onActivateSelected = { [weak self] in
            self?.executeSelectedRecipe()
        }
        listView.onEscape = { [weak self] in
            self?.close()
        }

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
            recipeListView?.update(recipes: [], hideEmptyState: true)
            applyMode(.compact, animated: true)
            return
        }

        let results = searchEngine.search(query: query, in: recipes)
        filteredRecipes = results.map(\.recipe)
        recipeListView?.update(recipes: filteredRecipes)
        recipeListView?.selectFirstRow()
        // Keep typing/navigation immediate; avoid perceived lag from list transition animation.
        applyMode(.expanded, animated: false)
    }

    private func moveSelectionFromInput(delta: Int) {
        guard !filteredRecipes.isEmpty else { return }
        applyMode(.expanded, animated: false)
        recipeListView?.moveSelection(delta: delta)
        if let input {
            panel?.makeFirstResponder(input)
        }
    }

    private func executeSelectedRecipe() {
        guard let recipe = recipeListView?.selectedRecipe() ?? filteredRecipes.first else { return }
        close()
        recipeRunner.run(recipe: recipe)
    }

    private func applyMode(_ newMode: PaletteMode, animated: Bool) {
        guard let panel, let container, let input, let listView = recipeListView else { return }
        let modeChanged = mode != newMode
        mode = newMode

        // When collapsing to compact, hide the list immediately to prevent
        // stale content flashing during the panel resize.
        if newMode == .compact && modeChanged {
            listView.alphaValue = 0
            listView.isHidden = true
        }

        let targetWidth = (newMode == .compact) ? compactWidth : expandedWidth
        let targetHeight = (newMode == .compact) ? compactHeight : expandedHeight
        if modeChanged && (abs(panel.frame.height - targetHeight) > 0.5 || abs(panel.frame.width - targetWidth) > 0.5) {
            var frame = panel.frame
            let deltaW = targetWidth - frame.width
            let deltaH = targetHeight - frame.height

            // Keep top edge fixed and expand mostly downward, while keeping horizontal center.
            frame.origin.x -= deltaW / 2
            frame.origin.y -= deltaH
            frame.size.width = targetWidth
            frame.size.height = targetHeight

            panel.setFrame(frame, display: true, animate: false)
        }

        let containerHeight = container.bounds.height
        let inputY = containerHeight - topPadding - inputHeight
        input.frame = NSRect(
            x: horizontalPadding,
            y: inputY,
            width: container.bounds.width - 2 * horizontalPadding,
            height: inputHeight
        )

        let finalListFrame = NSRect(
            x: horizontalPadding,
            y: listBottomPadding,
            width: container.bounds.width - 2 * horizontalPadding,
            height: max(0, inputY - listBottomPadding - 10)
        )

        if newMode == .expanded {
            if modeChanged && animated {
                animateListIn(listView, finalFrame: finalListFrame)
            } else {
                listView.alphaValue = 1
                listView.isHidden = false
                listView.frame = finalListFrame
            }
        } else {
            if modeChanged && animated {
                // List already hidden above; just reset frame
                listView.frame = NSRect.zero
            } else {
                listView.alphaValue = 0
                listView.isHidden = true
                listView.frame = NSRect.zero
            }
        }
    }

    private func animateListIn(_ listView: NSView, finalFrame: NSRect) {
        guard !isAnimatingListTransition else {
            listView.alphaValue = 1
            listView.isHidden = false
            listView.frame = finalFrame
            return
        }

        isAnimatingListTransition = true
        listView.isHidden = false
        listView.alphaValue = 0
        listView.frame = finalFrame.offsetBy(dx: 0, dy: -8)

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.14
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            listView.animator().alphaValue = 1
            listView.animator().frame = finalFrame
        } completionHandler: { [weak self] in
            self?.isAnimatingListTransition = false
        }
    }

    private func animateListOut(_ listView: NSView) {
        guard !isAnimatingListTransition else {
            listView.alphaValue = 0
            listView.isHidden = true
            listView.frame = NSRect.zero
            return
        }

        isAnimatingListTransition = true
        let startFrame = listView.frame

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.10
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            listView.animator().alphaValue = 0
            listView.animator().frame = startFrame.offsetBy(dx: 0, dy: -6)
        } completionHandler: { [weak self] in
            listView.isHidden = true
            listView.frame = NSRect.zero
            self?.isAnimatingListTransition = false
        }
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            close()
            return true
        }
        if commandSelector == #selector(NSResponder.insertNewline(_:)) {
            executeSelectedRecipe()
            return true
        }
        if commandSelector == #selector(NSResponder.moveDown(_:))
            || commandSelector == #selector(NSResponder.moveToEndOfDocument(_:))
            || commandSelector == #selector(NSResponder.moveToEndOfParagraph(_:)) {
            guard !filteredRecipes.isEmpty else { return true }
            recipeListView?.moveSelection(delta: 1)
            return true
        }
        if commandSelector == #selector(NSResponder.moveUp(_:))
            || commandSelector == #selector(NSResponder.moveToBeginningOfDocument(_:))
            || commandSelector == #selector(NSResponder.moveToBeginningOfParagraph(_:)) {
            guard !filteredRecipes.isEmpty else { return true }
            recipeListView?.moveSelection(delta: -1)
            return true
        }
        return false
    }
}
