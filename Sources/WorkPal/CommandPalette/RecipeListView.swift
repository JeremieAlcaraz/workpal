import AppKit

final class RecipeListView: NSView, NSTableViewDataSource, NSTableViewDelegate {
    private let scrollView = NSScrollView(frame: .zero)
    private let tableView = NSTableView(frame: .zero)
    private var recipes: [Recipe] = []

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

        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.frame = bounds
        scrollView.autoresizingMask = [.width, .height]

        addSubview(scrollView)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(recipes: [Recipe]) {
        self.recipes = recipes
        tableView.reloadData()
        if !recipes.isEmpty {
            tableView.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        }
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        recipes.count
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
