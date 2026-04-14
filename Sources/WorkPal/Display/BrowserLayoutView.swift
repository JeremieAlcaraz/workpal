import AppKit

// MARK: - Browser Layout Constants

private enum BrowserLayout {
    static let leftPanelRatio: CGFloat = 0.40
    static let minLeftWidth: CGFloat = 200
    static let minRightWidth: CGFloat = 280
    static let headerHeight: CGFloat = 48
    static let sectionLabelHeight: CGFloat = 24
    static let cornerRadius: CGFloat = 4
    static let panelPadding: CGFloat = 8

    // Panel header colors (dark terminal aesthetic)
    static let filesHeaderColor   = NSColor(red: 0.90, green: 0.55, blue: 0.20, alpha: 1) // amber
    static let resultsHeaderColor = NSColor(red: 0.30, green: 0.75, blue: 0.45, alpha: 1) // green
    static let detailHeaderColor  = NSColor(red: 0.70, green: 0.45, blue: 0.90, alpha: 1) // purple
    static let labelTextColor     = NSColor(red: 0.10, green: 0.10, blue: 0.12, alpha: 1) // near-black
    static let backgroundColor    = NSColor(red: 0.07, green: 0.07, blue: 0.10, alpha: 1)
    static let panelBorderColor   = NSColor(red: 0.25, green: 0.25, blue: 0.32, alpha: 1)
    static let textColor          = NSColor(red: 0.85, green: 0.85, blue: 0.90, alpha: 1)
    static let countColor         = NSColor(red: 0.50, green: 0.50, blue: 0.60, alpha: 1)
    static let monoFont           = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
}

// MARK: - Browser Layout View

/// Split-panel layout: left = search + results list, right = item detail preview.
///
/// Structure:
/// ┌─────────────────────┬──────────────────────────────┐
/// │ [Files]      20/20  │ [item title]                  │
/// │ > _                 │                               │
/// ├─────────────────────│  preview content...           │
/// │ [Results]           │                               │
/// │  • item             │                               │
/// └─────────────────────┴──────────────────────────────┘
///
final class BrowserLayoutView: NSObject, LayoutProtocol {
    typealias ContentView = NSView

    static let layoutIdentifier = "browser"

    // MARK: - SearchableLayoutProtocol callbacks

    var onSearchTextChanged: ((String) -> Void)?
    var onMoveSelection: ((Int) -> Void)?
    var onActivateSelection: (() -> Void)?
    var onEscapeRequested: (() -> Void)?
    var onSourceSelected: ((String) -> Void)?
    var onFilterToggled: ((String, Bool) -> Void)?

    // MARK: - Layout areas

    /// Root container embedded in the panel.
    let containerView: NSView

    /// Left bottom — where list/gallery/table views plug in.
    private let contentView: NSView

    /// Right panel — scrollable text preview.
    private let detailScrollView: NSScrollView
    private let detailTextView: NSTextView

    /// Left top — search input.
    private let searchField: NSTextField

    // Panel header labels
    private let filesLabel: NSTextField
    private let countLabel: NSTextField
    private let resultsLabel: NSTextField
    private let detailTitleLabel: NSTextField

    private let splitView: NSSplitView
    private let leftPane: NSView
    private let rightPane: NSView

    private var isCompactMode = false

    // MARK: - LayoutProtocol

    var contentArea: NSView { contentView }
    var navigationArea: NSView? { nil }
    var primaryResponder: NSView { searchField }
    var headerArea: NSView? { nil }
    var footerArea: NSView? { nil }
    var detailArea: NSView? { detailScrollView }

    // MARK: - Init

    override init() {
        containerView = NSView()
        contentView = NSView()
        leftPane = NSView()
        rightPane = NSView()
        splitView = NSSplitView()

        // Search field
        searchField = NSTextField()

        // Panel labels
        filesLabel = BrowserLayoutView.makePanelLabel("Files", color: BrowserLayout.filesHeaderColor)
        countLabel = BrowserLayoutView.makeCountLabel()
        resultsLabel = BrowserLayoutView.makePanelLabel("Results", color: BrowserLayout.resultsHeaderColor)
        detailTitleLabel = BrowserLayoutView.makePanelLabel("—", color: BrowserLayout.detailHeaderColor)

        // Detail text view
        detailScrollView = NSScrollView()
        detailTextView = NSTextView()

        super.init()

        setupViews()
        buildLayout()
    }

    func buildLayout() {
        // Constraints are applied in setupViews
    }

    // MARK: - Private setup

    private func setupViews() {
        containerView.wantsLayer = true
        containerView.layer?.backgroundColor = BrowserLayout.backgroundColor.cgColor
        containerView.translatesAutoresizingMaskIntoConstraints = false

        setupSplitView()
        setupLeftPane()
        setupRightPane()
        setupSearchField()
        setupDetailView()
        applyConstraints()
    }

    private func setupSplitView() {
        splitView.isVertical = true
        splitView.dividerStyle = .thin
        splitView.delegate = self
        splitView.translatesAutoresizingMaskIntoConstraints = false
        splitView.wantsLayer = true
        splitView.layer?.backgroundColor = BrowserLayout.backgroundColor.cgColor

        leftPane.wantsLayer = true
        leftPane.layer?.backgroundColor = BrowserLayout.backgroundColor.cgColor
        leftPane.translatesAutoresizingMaskIntoConstraints = false

        rightPane.wantsLayer = true
        rightPane.layer?.backgroundColor = BrowserLayout.backgroundColor.cgColor
        rightPane.translatesAutoresizingMaskIntoConstraints = false

        splitView.addArrangedSubview(leftPane)
        splitView.addArrangedSubview(rightPane)
        containerView.addSubview(splitView)
    }

    private func setupLeftPane() {
        // Files header row
        let filesRow = NSView()
        filesRow.translatesAutoresizingMaskIntoConstraints = false

        filesLabel.translatesAutoresizingMaskIntoConstraints = false
        countLabel.translatesAutoresizingMaskIntoConstraints = false
        filesRow.addSubview(filesLabel)
        filesRow.addSubview(countLabel)

        // Results section label
        resultsLabel.translatesAutoresizingMaskIntoConstraints = false

        // Content area (list plugs in here)
        contentView.translatesAutoresizingMaskIntoConstraints = false
        contentView.wantsLayer = true

        leftPane.addSubview(filesRow)
        leftPane.addSubview(searchField)
        leftPane.addSubview(resultsLabel)
        leftPane.addSubview(contentView)

        NSLayoutConstraint.activate([
            // Files header row
            filesRow.topAnchor.constraint(equalTo: leftPane.topAnchor, constant: BrowserLayout.panelPadding),
            filesRow.leadingAnchor.constraint(equalTo: leftPane.leadingAnchor, constant: BrowserLayout.panelPadding),
            filesRow.trailingAnchor.constraint(equalTo: leftPane.trailingAnchor, constant: -BrowserLayout.panelPadding),
            filesRow.heightAnchor.constraint(equalToConstant: BrowserLayout.sectionLabelHeight),

            filesLabel.leadingAnchor.constraint(equalTo: filesRow.leadingAnchor),
            filesLabel.centerYAnchor.constraint(equalTo: filesRow.centerYAnchor),

            countLabel.trailingAnchor.constraint(equalTo: filesRow.trailingAnchor),
            countLabel.centerYAnchor.constraint(equalTo: filesRow.centerYAnchor),

            // Search field
            searchField.topAnchor.constraint(equalTo: filesRow.bottomAnchor, constant: 4),
            searchField.leadingAnchor.constraint(equalTo: leftPane.leadingAnchor, constant: BrowserLayout.panelPadding),
            searchField.trailingAnchor.constraint(equalTo: leftPane.trailingAnchor, constant: -BrowserLayout.panelPadding),
            searchField.heightAnchor.constraint(equalToConstant: 24),

            // Results section label
            resultsLabel.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 6),
            resultsLabel.leadingAnchor.constraint(equalTo: leftPane.leadingAnchor, constant: BrowserLayout.panelPadding),
            resultsLabel.heightAnchor.constraint(equalToConstant: BrowserLayout.sectionLabelHeight),

            // Content area fills the rest
            contentView.topAnchor.constraint(equalTo: resultsLabel.bottomAnchor, constant: 4),
            contentView.leadingAnchor.constraint(equalTo: leftPane.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: leftPane.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: leftPane.bottomAnchor),
        ])
    }

    private func setupRightPane() {
        detailTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        detailScrollView.translatesAutoresizingMaskIntoConstraints = false

        rightPane.addSubview(detailTitleLabel)
        rightPane.addSubview(detailScrollView)

        NSLayoutConstraint.activate([
            detailTitleLabel.topAnchor.constraint(equalTo: rightPane.topAnchor, constant: BrowserLayout.panelPadding),
            detailTitleLabel.leadingAnchor.constraint(equalTo: rightPane.leadingAnchor, constant: BrowserLayout.panelPadding),
            detailTitleLabel.trailingAnchor.constraint(equalTo: rightPane.trailingAnchor, constant: -BrowserLayout.panelPadding),
            detailTitleLabel.heightAnchor.constraint(equalToConstant: BrowserLayout.sectionLabelHeight),

            detailScrollView.topAnchor.constraint(equalTo: detailTitleLabel.bottomAnchor, constant: 4),
            detailScrollView.leadingAnchor.constraint(equalTo: rightPane.leadingAnchor),
            detailScrollView.trailingAnchor.constraint(equalTo: rightPane.trailingAnchor),
            detailScrollView.bottomAnchor.constraint(equalTo: rightPane.bottomAnchor),
        ])
    }

    private func setupSearchField() {
        searchField.translatesAutoresizingMaskIntoConstraints = false
        searchField.isBezeled = false
        searchField.isBordered = false
        searchField.drawsBackground = false
        searchField.placeholderString = "> "
        searchField.font = BrowserLayout.monoFont
        searchField.textColor = BrowserLayout.textColor
        searchField.focusRingType = .none
        searchField.delegate = self
    }

    private func setupDetailView() {
        detailScrollView.hasVerticalScroller = true
        detailScrollView.hasHorizontalScroller = false
        detailScrollView.autohidesScrollers = true
        detailScrollView.drawsBackground = false

        detailTextView.isEditable = false
        detailTextView.isSelectable = true
        detailTextView.drawsBackground = false
        detailTextView.textColor = BrowserLayout.textColor
        detailTextView.font = BrowserLayout.monoFont
        detailTextView.textContainerInset = NSSize(width: 8, height: 8)
        detailTextView.isVerticallyResizable = true
        detailTextView.isHorizontallyResizable = false
        detailTextView.autoresizingMask = [.width]

        detailScrollView.documentView = detailTextView
    }

    private func applyConstraints() {
        NSLayoutConstraint.activate([
            splitView.topAnchor.constraint(equalTo: containerView.topAnchor),
            splitView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            splitView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            splitView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),
        ])
    }

    // MARK: - Factory helpers

    private static func makePanelLabel(_ title: String, color: NSColor) -> NSTextField {
        let label = NSTextField(labelWithString: " \(title) ")
        label.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .semibold)
        label.textColor = BrowserLayout.labelTextColor
        label.isBezeled = false
        label.drawsBackground = true
        label.backgroundColor = color
        label.wantsLayer = true
        label.layer?.cornerRadius = BrowserLayout.cornerRadius
        label.layer?.masksToBounds = true
        return label
    }

    private static func makeCountLabel() -> NSTextField {
        let label = NSTextField(labelWithString: "0/0")
        label.font = BrowserLayout.monoFont
        label.textColor = BrowserLayout.countColor
        label.isBezeled = false
        label.drawsBackground = false
        return label
    }
}

// MARK: - SearchableLayoutProtocol

extension BrowserLayoutView: SearchableLayoutProtocol {
    func setSources(_ sources: [String]) {
        // Browser layout does not show source tabs — no-op for now.
    }

    func setFilters(_ filters: [String]) {
        // Browser layout does not show filter checkboxes — no-op for now.
    }

    func setSearchText(_ text: String) {
        searchField.stringValue = text
    }

    func clearSearch() {
        searchField.stringValue = ""
    }

    func focusSearch() {
        searchField.window?.makeFirstResponder(searchField)
    }

    func setCompactMode(_ compact: Bool) {
        isCompactMode = compact
        // In compact mode hide the detail pane and results area,
        // but keep the search field visible.
        rightPane.isHidden = compact
        contentView.isHidden = compact
        resultsLabel.isHidden = compact
        countLabel.isHidden = compact
        filesLabel.isHidden = compact
    }

    func setItemCount(_ count: Int) {
        // Update asynchronously to avoid NSTextField layout issues during view updates.
        DispatchQueue.main.async { [weak self] in
            self?.countLabel.stringValue = "\(count)/\(count)"
        }
    }

    func addViewModeButtons(to composer: DefaultDisplayComposer) {
        // Browser layout does not embed view-mode buttons in the header.
    }
}

// MARK: - Detail Panel

extension BrowserLayoutView {
    /// Updates the right panel with preview content for the given item title and text.
    func showDetail(title: String, content: String) {
        detailTitleLabel.stringValue = " \(title) "
        detailTextView.string = content
        // Scroll to top on new content
        detailTextView.scrollToBeginningOfDocument(nil)
    }

    /// Clears the detail panel.
    func clearDetail() {
        detailTitleLabel.stringValue = " — "
        detailTextView.string = ""
    }
}

// MARK: - NSSplitViewDelegate

extension BrowserLayoutView: NSSplitViewDelegate {
    func splitView(_ splitView: NSSplitView, constrainMinCoordinate proposedMinimumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat {
        BrowserLayout.minLeftWidth
    }

    func splitView(_ splitView: NSSplitView, constrainMaxCoordinate proposedMaximumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat {
        splitView.bounds.width - BrowserLayout.minRightWidth
    }

    func splitView(_ splitView: NSSplitView, shouldAdjustSizeOfSubview view: NSView) -> Bool {
        // Right pane absorbs resize; left pane stays fixed.
        view === rightPane
    }
}

// MARK: - NSTextFieldDelegate

extension BrowserLayoutView: NSTextFieldDelegate {
    func controlTextDidChange(_ obj: Notification) {
        guard let field = obj.object as? NSTextField else { return }
        onSearchTextChanged?(field.stringValue)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.moveDown(_:)):
            onMoveSelection?(1)
            return true
        case #selector(NSResponder.moveUp(_:)):
            onMoveSelection?(-1)
            return true
        case #selector(NSResponder.insertNewline(_:)):
            onActivateSelection?()
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            onEscapeRequested?()
            return true
        default:
            return false
        }
    }
}
