import AppKit

/// Columnar table view for displaying DisplayItem items.
///
/// Renders items as rows with columns: Name, Description, Tags, Risk.
/// Supports sortable columns, alternating row colors, selection, and context menus.
final class TableDisplayView: NSObject, ViewProtocol {
    typealias Item = DisplayItem

    static let viewIdentifier = "table"

    // MARK: - Callbacks

    var onSelect: ((DisplayItem) -> Void)?
    var onRefresh: (() -> Void)?
    var onContextMenu: ((DisplayItem, NSPoint) -> Void)?

    // MARK: - Table columns

    private enum Column: String, CaseIterable {
        case name = "name"
        case description = "description"
        case tags = "tags"
        case risk = "risk"

        var title: String {
            switch self {
            case .name:       return "Name"
            case .description: return "Description"
            case .tags:        return "Tags"
            case .risk:        return "Risk"
            }
        }

        var identifier: NSUserInterfaceItemIdentifier {
            NSUserInterfaceItemIdentifier(rawValue)
        }
    }

    // MARK: - Views

    private let scrollView: NSScrollView = {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        return scrollView
    }()

    private let tableView: NSTableView = {
        let tableView = NSTableView()
        tableView.style = .inset
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.allowsColumnReordering = true
        tableView.allowsColumnResizing = true
        tableView.allowsMultipleSelection = false
        tableView.rowHeight = 24
        tableView.gridStyleMask = [.solidHorizontalGridLineMask]
        return tableView
    }()

    private var content: [DisplayItem] = []
    private var suppressSelectionCallback = false

    var view: NSView {
        scrollView
    }

    // MARK: - Lifecycle

    override init() {
        super.init()
        setupColumns()
        setupDelegates()
        scrollView.documentView = tableView
    }

    // MARK: - Setup

    private func setupColumns() {
        for column in Column.allCases {
            let tableColumn = NSTableColumn(identifier: column.identifier)
            tableColumn.title = column.title
            tableColumn.sortDescriptorPrototype = NSSortDescriptor(key: column.rawValue, ascending: true)
            tableColumn.isEditable = false

            // Set minimum widths
            switch column {
            case .name:        tableColumn.minWidth = 150
            case .description: tableColumn.minWidth = 200
            case .tags:        tableColumn.minWidth = 120
            case .risk:        tableColumn.minWidth = 80
            }

            tableView.addTableColumn(tableColumn)
        }

        tableView.headerView = NSTableHeaderView()
    }

    private func setupDelegates() {
        tableView.delegate = self
        tableView.dataSource = self
    }

    // MARK: - ViewProtocol

    func setContent(_ items: [DisplayItem]) {
        content = items
        tableView.reloadData()
    }

    func didSelectIndex(_ index: Int) {
        guard index >= 0 && index < content.count else { return }
        suppressSelectionCallback = true
        tableView.selectRowIndexes(IndexSet(integer: index), byExtendingSelection: false)
        tableView.scrollRowToVisible(index)
    }

    var selectedIndex: Int? {
        tableView.selectedRow >= 0 ? tableView.selectedRow : nil
    }
}

// MARK: - NSTableViewDataSource

extension TableDisplayView: NSTableViewDataSource {
    func numberOfRows(in tableView: NSTableView) -> Int {
        content.count
    }

    func tableView(_ tableView: NSTableView, sortDescriptorsDidChange oldDescriptors: [NSSortDescriptor]) {
        guard let sortDescriptor = tableView.sortDescriptors.first,
              let key = sortDescriptor.key else { return }

        let ascending = sortDescriptor.ascending

        switch key {
        case Column.name.rawValue:
            content.sort { ascending ? $0.displayTitle < $1.displayTitle : $0.displayTitle > $1.displayTitle }
        case Column.description.rawValue:
            content.sort {
                let a = $0.displaySubtitle ?? ""
                let b = $1.displaySubtitle ?? ""
                return ascending ? a < b : a > b
            }
        case Column.tags.rawValue:
            content.sort {
                let a = $0.displayMetadata.tags.joined(separator: ", ")
                let b = $1.displayMetadata.tags.joined(separator: ", ")
                return ascending ? a < b : a > b
            }
        case Column.risk.rawValue:
            content.sort {
                let order: [DisplayRiskLevel] = [.safe, .confirm, .danger]
                let a = order.firstIndex(of: $0.displayMetadata.riskLevel) ?? 0
                let b = order.firstIndex(of: $1.displayMetadata.riskLevel) ?? 0
                return ascending ? a < b : a > b
            }
        default:
            break
        }

        tableView.reloadData()
    }
}

// MARK: - NSTableViewDelegate

extension TableDisplayView: NSTableViewDelegate {
    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let column = Column(rawValue: tableColumn?.identifier.rawValue ?? ""),
              row < content.count else { return nil }

        let item = content[row]
        let cellIdentifier = NSUserInterfaceItemIdentifier("TableCell_\(column.rawValue)")

        let textField: NSTextField
        if let existing = tableView.makeView(withIdentifier: cellIdentifier, owner: nil) as? NSTextField {
            textField = existing
        } else {
            textField = NSTextField(labelWithString: "")
            textField.identifier = cellIdentifier
            textField.lineBreakMode = .byTruncatingTail
            textField.cell?.truncatesLastVisibleLine = true
        }

        switch column {
        case .name:
            textField.stringValue = item.displayTitle
        case .description:
            textField.stringValue = item.displaySubtitle ?? ""
        case .tags:
            textField.stringValue = item.displayMetadata.tags.joined(separator: ", ")
        case .risk:
            textField.stringValue = item.displayMetadata.riskLevel.rawValue.capitalized
            textField.textColor = riskColor(for: item.displayMetadata.riskLevel)
        }

        return textField
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        if suppressSelectionCallback {
            suppressSelectionCallback = false
            return
        }

        let selectedRow = tableView.selectedRow
        guard selectedRow >= 0 && selectedRow < content.count else { return }
        onSelect?(content[selectedRow])
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        let rowView = NSTableRowView()
        return rowView
    }

    // MARK: - Context Menu

    func tableView(_ tableView: NSTableView, row: Int, willDisplayContextMenu menu: NSMenu, event: NSEvent) {
        // Remove existing menu items added by us
        menu.items.removeAll { $0.identifier?.rawValue.hasPrefix("workpal_") == true }

        guard row >= 0 && row < content.count else { return }
        let item = content[row]

        let menuItem = NSMenuItem(title: item.displayTitle, action: nil, keyEquivalent: "")
        menuItem.identifier = NSUserInterfaceItemIdentifier("workpal_context_header")
        menuItem.isEnabled = false
        menu.insertItem(menuItem, at: 0)

        if menu.items.count > 1 {
            menu.insertItem(NSMenuItem.separator(), at: 1)
        }
    }
}

// MARK: - Helpers

private func riskColor(for level: DisplayRiskLevel) -> NSColor {
    switch level {
    case .safe:
        return .systemGreen
    case .confirm:
        return .systemOrange
    case .danger:
        return .systemRed
    }
}
