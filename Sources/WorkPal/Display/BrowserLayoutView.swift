import AppKit

// MARK: - Browser Layout Constants

private enum BrowserLayout {
    static let leftPanelRatio: CGFloat = 0.50
    static let minLeftWidth: CGFloat = 200
    static let minRightWidth: CGFloat = 200
    static let sectionLabelHeight: CGFloat = 28
    static let cornerRadius: CGFloat = 6
    static let panelPadding: CGFloat = 10
    static let labelCornerRadius: CGFloat = 4

    // Panel header colors — Catppuccin Frappé tokens
    static let filesHeaderColor   = CatppuccinFrappeTheme.rosewater
    static let resultsHeaderColor = CatppuccinFrappeTheme.green
    static let detailHeaderColor  = CatppuccinFrappeTheme.mauve
    static let labelTextColor     = CatppuccinFrappeTheme.mantle
    static let backgroundColor    = CatppuccinFrappeTheme.mantle
    static let panelBg            = CatppuccinFrappeTheme.base
    static let listBorderColor    = CatppuccinFrappeTheme.blue.withAlphaComponent(0.25)
    static let textColor          = CatppuccinFrappeTheme.text
    static let countColor         = CatppuccinFrappeTheme.subtext0
    static let dividerColor       = CatppuccinFrappeTheme.blue.withAlphaComponent(0.20)
    static let monoFont           = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
}

// MARK: - Browser Layout View

/// Split-panel layout: left = search + results list, right = item detail preview.
///
/// Structure:
/// ┌──────────────────────┬──────────────────────────────┐
/// │      [ Files ]       │      [ Package.swift ]       │
/// │ > _        126/126   │                               │
/// ├──────────────────────│  preview content...           │
/// │     [ Results ]      │                               │
/// │  ⤷ item              │                               │
/// └──────────────────────┴──────────────────────────────┘
///
final class BrowserLayoutView: NSObject, LayoutProtocol {
    typealias ContentView = NSView

    static let layoutIdentifier = "browser"

    // MARK: - SearchableLayoutProtocol callbacks

    var onSearchTextChanged: ((String) -> Void)?
    var onMoveSelection: ((Int) -> Void)?
    var onActivateSelection: (() -> Void)?
    var onEscapeRequested: (() -> Void)?
    var onTabRequested: (() -> Void)?
    var onBackTabRequested: (() -> Void)?
    var onSourceSelected: ((String) -> Void)?
    var onFilterToggled: ((String, Bool) -> Void)?

    // MARK: - Layout areas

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

    // Dividers
    private let leftDivider: NSView
    private let rightDivider: NSView

    // List container with border
    private let listContainer: NSView

    private let splitView: NSSplitView
    private let leftPane: NSView
    private let rightPane: NSView

    private var isCompactMode = false
    private var initialSplitDone = false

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
        listContainer = NSView()

        searchField = NSTextField()

        filesLabel = BrowserLayoutView.makePanelLabel("Files", color: BrowserLayout.filesHeaderColor)
        countLabel = BrowserLayoutView.makeCountLabel()
        resultsLabel = BrowserLayoutView.makePanelLabel("Results", color: BrowserLayout.resultsHeaderColor)
        detailTitleLabel = BrowserLayoutView.makePanelLabel("—", color: BrowserLayout.detailHeaderColor)

        leftDivider = BrowserLayoutView.makeDivider()
        rightDivider = BrowserLayoutView.makeDivider()

        detailScrollView = NSScrollView()
        detailTextView = NSTextView()

        super.init()

        setupViews()
        buildLayout()
    }

    func buildLayout() {
        // Constraints applied in setupViews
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
        splitView.layer?.backgroundColor = BrowserLayout.dividerColor.cgColor

        leftPane.wantsLayer = true
        leftPane.layer?.backgroundColor = BrowserLayout.panelBg.cgColor
        leftPane.translatesAutoresizingMaskIntoConstraints = false

        rightPane.wantsLayer = true
        rightPane.layer?.backgroundColor = BrowserLayout.panelBg.cgColor
        rightPane.translatesAutoresizingMaskIntoConstraints = false

        splitView.addArrangedSubview(leftPane)
        splitView.addArrangedSubview(rightPane)
        containerView.addSubview(splitView)
    }

    private func setupLeftPane() {
        // Files header — centered label
        filesLabel.translatesAutoresizingMaskIntoConstraints = false
        countLabel.translatesAutoresizingMaskIntoConstraints = false

        // Results section label — centered
        resultsLabel.translatesAutoresizingMaskIntoConstraints = false

        // Left dividers
        leftDivider.translatesAutoresizingMaskIntoConstraints = false

        // List container with border
        listContainer.wantsLayer = true
        listContainer.layer?.backgroundColor = BrowserLayout.backgroundColor.cgColor
        listContainer.layer?.borderColor = BrowserLayout.listBorderColor.cgColor
        listContainer.layer?.borderWidth = 1
        listContainer.layer?.cornerRadius = BrowserLayout.cornerRadius
        listContainer.translatesAutoresizingMaskIntoConstraints = false

        contentView.translatesAutoresizingMaskIntoConstraints = false
        contentView.wantsLayer = true
        listContainer.addSubview(contentView)

        leftPane.addSubview(filesLabel)
        leftPane.addSubview(countLabel)
        leftPane.addSubview(searchField)
        leftPane.addSubview(leftDivider)
        leftPane.addSubview(resultsLabel)
        leftPane.addSubview(listContainer)

        let p = BrowserLayout.panelPadding

        NSLayoutConstraint.activate([
            // Files label — centered horizontally
            filesLabel.topAnchor.constraint(equalTo: leftPane.topAnchor, constant: p),
            filesLabel.centerXAnchor.constraint(equalTo: leftPane.centerXAnchor),
            filesLabel.heightAnchor.constraint(equalToConstant: BrowserLayout.sectionLabelHeight),

            // Count label — trailing of Files row
            countLabel.centerYAnchor.constraint(equalTo: filesLabel.centerYAnchor),
            countLabel.trailingAnchor.constraint(equalTo: leftPane.trailingAnchor, constant: -p),

            // Search field below Files label
            searchField.topAnchor.constraint(equalTo: filesLabel.bottomAnchor, constant: 6),
            searchField.leadingAnchor.constraint(equalTo: leftPane.leadingAnchor, constant: p),
            searchField.trailingAnchor.constraint(equalTo: leftPane.trailingAnchor, constant: -p),
            searchField.heightAnchor.constraint(equalToConstant: 22),

            // Divider
            leftDivider.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 8),
            leftDivider.leadingAnchor.constraint(equalTo: leftPane.leadingAnchor, constant: p),
            leftDivider.trailingAnchor.constraint(equalTo: leftPane.trailingAnchor, constant: -p),
            leftDivider.heightAnchor.constraint(equalToConstant: 1),

            // Results label — centered
            resultsLabel.topAnchor.constraint(equalTo: leftDivider.bottomAnchor, constant: 8),
            resultsLabel.centerXAnchor.constraint(equalTo: leftPane.centerXAnchor),
            resultsLabel.heightAnchor.constraint(equalToConstant: BrowserLayout.sectionLabelHeight),

            // List container with border
            listContainer.topAnchor.constraint(equalTo: resultsLabel.bottomAnchor, constant: 6),
            listContainer.leadingAnchor.constraint(equalTo: leftPane.leadingAnchor, constant: p),
            listContainer.trailingAnchor.constraint(equalTo: leftPane.trailingAnchor, constant: -p),
            listContainer.bottomAnchor.constraint(equalTo: leftPane.bottomAnchor, constant: -p),

            // Content fills list container
            contentView.topAnchor.constraint(equalTo: listContainer.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: listContainer.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: listContainer.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: listContainer.bottomAnchor),
        ])
    }

    private func setupRightPane() {
        detailTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        detailScrollView.translatesAutoresizingMaskIntoConstraints = false
        rightDivider.translatesAutoresizingMaskIntoConstraints = false

        rightPane.addSubview(detailTitleLabel)
        rightPane.addSubview(rightDivider)
        rightPane.addSubview(detailScrollView)

        let p = BrowserLayout.panelPadding

        NSLayoutConstraint.activate([
            // Title centered
            detailTitleLabel.topAnchor.constraint(equalTo: rightPane.topAnchor, constant: p),
            detailTitleLabel.centerXAnchor.constraint(equalTo: rightPane.centerXAnchor),
            detailTitleLabel.heightAnchor.constraint(equalToConstant: BrowserLayout.sectionLabelHeight),

            // Divider under title
            rightDivider.topAnchor.constraint(equalTo: detailTitleLabel.bottomAnchor, constant: 6),
            rightDivider.leadingAnchor.constraint(equalTo: rightPane.leadingAnchor, constant: p),
            rightDivider.trailingAnchor.constraint(equalTo: rightPane.trailingAnchor, constant: -p),
            rightDivider.heightAnchor.constraint(equalToConstant: 1),

            detailScrollView.topAnchor.constraint(equalTo: rightDivider.bottomAnchor, constant: 4),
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

        if let cell = searchField.cell as? NSTextFieldCell {
            cell.placeholderAttributedString = NSAttributedString(
                string: "> ",
                attributes: [
                    .foregroundColor: BrowserLayout.countColor,
                    .font: BrowserLayout.monoFont
                ]
            )
        }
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
        detailTextView.textContainerInset = NSSize(width: 12, height: 12)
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
        label.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .semibold)
        label.textColor = BrowserLayout.labelTextColor
        label.isBezeled = false
        label.drawsBackground = true
        label.backgroundColor = color
        label.alignment = .center
        label.wantsLayer = true
        label.layer?.cornerRadius = BrowserLayout.labelCornerRadius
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

    private static func makeDivider() -> NSView {
        let v = NSView()
        v.wantsLayer = true
        v.layer?.backgroundColor = BrowserLayout.dividerColor.cgColor
        return v
    }
}

// MARK: - SearchableLayoutProtocol

extension BrowserLayoutView: SearchableLayoutProtocol {
    func setSources(_ sources: [String]) {}
    func setFilters(_ filters: [String]) {}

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
        rightPane.isHidden = compact
        listContainer.isHidden = compact
        resultsLabel.isHidden = compact
        countLabel.isHidden = compact
        filesLabel.isHidden = compact
        leftDivider.isHidden = compact
    }

    func setItemCount(_ count: Int) {
        DispatchQueue.main.async { [weak self] in
            self?.countLabel.stringValue = "\(count)/\(count)"
        }
    }

    func addViewModeButtons(to composer: DefaultDisplayComposer) {}
}

// MARK: - Detail Panel

extension BrowserLayoutView {
    func showDetail(title: String, content: String) {
        detailTitleLabel.stringValue = " \(title) "
        detailTextView.string = content
        detailTextView.scrollToBeginningOfDocument(nil)
    }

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
        view === rightPane
    }

    func splitViewDidResizeSubviews(_ notification: Notification) {
        guard !initialSplitDone else { return }
        let w = splitView.bounds.width
        guard w > 0 else { return }
        initialSplitDone = true
        splitView.setPosition((w * BrowserLayout.leftPanelRatio).rounded(), ofDividerAt: 0)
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
        case #selector(NSResponder.insertTab(_:)):
            onTabRequested?()
            return true
        case #selector(NSResponder.insertBacktab(_:)):
            onBackTabRequested?()
            return true
        default:
            return false
        }
    }
}
