import AppKit
import Carbon

private final class RecipeTableView: NSTableView {
    var onEnter: (() -> Void)?
    var onEscape: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        if event.keyCode == UInt16(kVK_Return) || event.keyCode == UInt16(kVK_ANSI_KeypadEnter) {
            onEnter?()
            return
        }
        if event.keyCode == UInt16(kVK_Escape) {
            onEscape?()
            return
        }
        super.keyDown(with: event)
    }
}

private final class RecipeGlowRowView: NSTableRowView {
    override func drawSelection(in dirtyRect: NSRect) {
        guard selectionHighlightStyle != .none else { return }

        let rect = bounds.insetBy(dx: 2, dy: 1)
        let path = NSBezierPath(roundedRect: rect, xRadius: 9, yRadius: 9)

        NSGraphicsContext.current?.saveGraphicsState()
        let glow = NSShadow()
        glow.shadowBlurRadius = 12
        glow.shadowOffset = .zero
        glow.shadowColor = NSColor.white.withAlphaComponent(0.45)
        glow.set()

        CatppuccinFrappeTheme.blue.withAlphaComponent(0.20).setFill()
        path.fill()

        NSColor.white.withAlphaComponent(0.95).setStroke()
        path.lineWidth = 1.3
        path.stroke()
        NSGraphicsContext.current?.restoreGraphicsState()
    }
}

final class RecipeListView: NSView, NSTableViewDataSource, NSTableViewDelegate {
    private let scrollView = NSScrollView(frame: .zero)
    private let tableView = RecipeTableView(frame: .zero)
    private let emptyStateLabel = NSTextField(labelWithString: "Oups, je n'ai rien trouve pour l'instant. On va trouver ensemble 💜")
    private var recipes: [Recipe] = []
    var onActivateSelected: (() -> Void)?
    var onEscape: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("recipe"))
        column.title = "Recipe"
        column.resizingMask = .autoresizingMask
        tableView.addTableColumn(column)
        tableView.headerView = nil
        tableView.rowHeight = 38
        tableView.intercellSpacing = NSSize(width: 0, height: 6)
        tableView.backgroundColor = .clear
        tableView.selectionHighlightStyle = .regular
        tableView.focusRingType = .none
        tableView.delegate = self
        tableView.dataSource = self
        tableView.target = self
        tableView.doubleAction = #selector(doubleClickedRow)
        tableView.onEnter = { [weak self] in
            self?.onActivateSelected?()
        }
        tableView.onEscape = { [weak self] in
            self?.onEscape?()
        }

        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.frame = bounds
        scrollView.autoresizingMask = [.width, .height]

        addSubview(scrollView)

        emptyStateLabel.font = NSFont.systemFont(ofSize: 18, weight: .semibold)
        emptyStateLabel.textColor = CatppuccinFrappeTheme.subtext0.withAlphaComponent(0.96)
        emptyStateLabel.alignment = .center
        emptyStateLabel.lineBreakMode = .byWordWrapping
        emptyStateLabel.maximumNumberOfLines = 2
        emptyStateLabel.frame = NSRect(x: 24, y: bounds.midY - 20, width: bounds.width - 48, height: 40)
        emptyStateLabel.autoresizingMask = [.width, .minYMargin, .maxYMargin]
        emptyStateLabel.isHidden = true

        addSubview(emptyStateLabel)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(recipes: [Recipe], hideEmptyState: Bool = false) {
        self.recipes = recipes
        tableView.reloadData()
        if !recipes.isEmpty {
            tableView.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
            emptyStateLabel.isHidden = true
            scrollView.isHidden = false
        } else {
            tableView.deselectAll(nil)
            emptyStateLabel.isHidden = hideEmptyState
            scrollView.isHidden = true
        }
    }

    func focusList() {
        if tableView.selectedRow < 0, !recipes.isEmpty {
            tableView.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        }
        window?.makeFirstResponder(tableView)
    }

    func selectFirstRow() {
        guard !recipes.isEmpty else { return }
        tableView.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        tableView.scrollRowToVisible(0)
    }

    func moveSelection(delta: Int) {
        guard !recipes.isEmpty else { return }
        let current = max(0, tableView.selectedRow)
        let next = min(max(0, current + delta), recipes.count - 1)
        tableView.selectRowIndexes(IndexSet(integer: next), byExtendingSelection: false)
        tableView.scrollRowToVisible(next)
    }

    func selectedRecipe() -> Recipe? {
        let row = tableView.selectedRow
        guard row >= 0, row < recipes.count else { return nil }
        return recipes[row]
    }

    @objc
    private func doubleClickedRow() {
        onActivateSelected?()
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        recipes.count
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        RecipeGlowRowView()
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let id = NSUserInterfaceItemIdentifier("RecipeCell")
        let title = recipes[row].title
        let subtitle = recipes[row].id

        let container: NSView
        let titleField: NSTextField
        let subtitleField: NSTextField

        if let reused = tableView.makeView(withIdentifier: id, owner: self),
           let t = reused.viewWithTag(1) as? NSTextField,
           let s = reused.viewWithTag(2) as? NSTextField {
            container = reused
            titleField = t
            subtitleField = s
        } else {
            container = NSView(frame: NSRect(x: 0, y: 0, width: tableView.bounds.width, height: 38))
            container.identifier = id

            titleField = NSTextField(labelWithString: "")
            titleField.tag = 1
            titleField.font = NSFont.systemFont(ofSize: 14, weight: .semibold)
            titleField.textColor = CatppuccinFrappeTheme.text
            titleField.frame = NSRect(x: 10, y: 18, width: tableView.bounds.width - 20, height: 17)

            subtitleField = NSTextField(labelWithString: "")
            subtitleField.tag = 2
            subtitleField.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
            subtitleField.textColor = CatppuccinFrappeTheme.subtext0
            subtitleField.frame = NSRect(x: 10, y: 3, width: tableView.bounds.width - 20, height: 14)

            container.addSubview(titleField)
            container.addSubview(subtitleField)
        }

        titleField.stringValue = title
        subtitleField.stringValue = subtitle

        return container
    }
}
