import AppKit
import ObjectiveC

/// Concrete SEARCH layout implementation with real AppKit views.
///
/// SEARCH layout structure:
/// ┌─────────────────────────────────────┐
/// │ HEADER: Search field                │
/// ├──────────┬──────────────────────────┤
/// │ NAV:     │ CONTENT:                 │
/// │ Sources  │ (filled by view)          │
/// │ Filters  │                          │
/// └──────────┴──────────────────────────┘
final class SearchLayoutView: NSObject, LayoutProtocol {
    typealias ContentView = NSView

    // MARK: - Layout Properties (from SearchLayout)

    static let layoutIdentifier = "search"

    let containerView: NSView
    let headerView: NSView
    let navigationView: NSView
    let contentView: NSView
    let footerView: NSView?

    var contentArea: NSView { contentView }
    var navigationArea: NSView? { navigationView }
    var headerArea: NSView? { headerView }
    var footerArea: NSView? { footerView }
    var primaryResponder: NSView { searchField }

    func buildLayout() {
        // Layout already built in init via setupConstraints()
    }

    // MARK: - Components

    /// Search text field in header.
    let searchField: NSTextField

    /// Navigation panel for sources/filters.
    let navigationPanel: NavigationPanelView

    // MARK: - Callbacks

    /// Called when search text changes.
    var onSearchTextChanged: ((String) -> Void)?

    /// Called when a source is selected in nav panel.
    var onSourceSelected: ((String) -> Void)?

    /// Called when a filter is toggled.
    var onFilterToggled: ((String, Bool) -> Void)?

    // MARK: - Initialization

    override init() {
        self.containerView = NSView()
        self.headerView = NSView()
        self.navigationView = NSView()
        self.contentView = NSView()
        self.footerView = nil
        self.searchField = NSTextField()
        self.navigationPanel = NavigationPanelView()

        super.init()

        setupViews()
        setupSearchField()
        setupNavigationPanel()
        setupConstraints()
        buildLayout()
    }

    /// Creates a SEARCH layout with custom dimensions.
    init(headerHeight: CGFloat, navigationWidth: CGFloat) {
        self.containerView = NSView()
        self.headerView = NSView()
        self.navigationView = NSView()
        self.contentView = NSView()
        self.footerView = nil
        self.searchField = NSTextField()
        self.navigationPanel = NavigationPanelView()

        super.init()

        setupViews()
        setupSearchField()
        setupNavigationPanel()
        applyConstraints(headerHeight: headerHeight, navigationWidth: navigationWidth)
    }

    // MARK: - Setup

    private func setupViews() {
        containerView.addSubview(headerView)
        containerView.addSubview(navigationView)
        containerView.addSubview(contentView)
    }

    private func setupSearchField() {
        searchField.placeholderString = "Search..."
        searchField.translatesAutoresizingMaskIntoConstraints = false
        searchField.focusRingType = .none
        searchField.bezelStyle = .roundedBezel
        searchField.font = .systemFont(ofSize: 14)
        searchField.delegate = self

        // Configure cell
        if let cell = searchField.cell as? NSTextFieldCell {
            cell.placeholderString = "Search commands..."
        }

        headerView.addSubview(searchField)
    }

    private func setupNavigationPanel() {
        navigationPanel.translatesAutoresizingMaskIntoConstraints = false
        navigationPanel.onSourceSelected = { [weak self] source in
            self?.onSourceSelected?(source)
        }
        navigationPanel.onFilterToggled = { [weak self] filter, enabled in
            self?.onFilterToggled?(filter, enabled)
        }

        navigationView.addSubview(navigationPanel)
    }

    private func setupConstraints() {
        applyConstraints(
            headerHeight: SearchLayout.defaultHeaderHeight,
            navigationWidth: SearchLayout.defaultNavigationWidth
        )
    }

    private func applyConstraints(
        headerHeight: CGFloat = SearchLayout.defaultHeaderHeight,
        navigationWidth: CGFloat = SearchLayout.defaultNavigationWidth
    ) {
        containerView.translatesAutoresizingMaskIntoConstraints = false
        headerView.translatesAutoresizingMaskIntoConstraints = false
        navigationView.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            // Header: full width, fixed height
            headerView.topAnchor.constraint(equalTo: containerView.topAnchor),
            headerView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            headerView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            headerView.heightAnchor.constraint(equalToConstant: headerHeight),

            // Navigation: below header, fixed width
            navigationView.topAnchor.constraint(equalTo: headerView.bottomAnchor),
            navigationView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            navigationView.widthAnchor.constraint(equalToConstant: navigationWidth),
            navigationView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),

            // Content: fills remaining space
            contentView.topAnchor.constraint(equalTo: headerView.bottomAnchor),
            contentView.leadingAnchor.constraint(equalTo: navigationView.trailingAnchor),
            contentView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),

            // Search field in header (with padding)
            searchField.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 12),
            searchField.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -12),
            searchField.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),

            // Navigation panel fills nav view
            navigationPanel.topAnchor.constraint(equalTo: navigationView.topAnchor),
            navigationPanel.leadingAnchor.constraint(equalTo: navigationView.leadingAnchor),
            navigationPanel.trailingAnchor.constraint(equalTo: navigationView.trailingAnchor),
            navigationPanel.bottomAnchor.constraint(equalTo: navigationView.bottomAnchor)
        ])
    }

    // MARK: - Public API

    /// Sets available sources in the navigation panel.
    func setSources(_ sources: [String]) {
        navigationPanel.setSources(sources)
    }

    /// Sets available filters in the navigation panel.
    func setFilters(_ filters: [String]) {
        navigationPanel.setFilters(filters)
    }

    /// Updates the search field text programmatically.
    func setSearchText(_ text: String) {
        searchField.stringValue = text
    }

    /// Clears the search field.
    func clearSearch() {
        searchField.stringValue = ""
    }

    /// Makes search field first responder.
    func focusSearch() {
        headerView.window?.makeFirstResponder(searchField)
    }

    /// Adds view mode buttons to the navigation panel.
    func addViewModeButtons(to composer: DefaultDisplayComposer) {
        navigationPanel.addViewModeButtons(to: composer)
    }
}

// MARK: - NSTextFieldDelegate

extension SearchLayoutView: NSTextFieldDelegate {
    func controlTextDidChange(_ obj: Notification) {
        guard let textField = obj.object as? NSTextField else { return }
        onSearchTextChanged?(textField.stringValue)
    }
}

// MARK: - NavigationPanelView

/// Navigation panel for sources and filters.
final class NavigationPanelView: NSView {
    // MARK: - Associated Keys for button callbacks

    private struct AssociatedKeys {
        static var composer = "composer"
    }

    // MARK: - Callbacks

    var onSourceSelected: ((String) -> Void)?
    var onFilterToggled: ((String, Bool) -> Void)?

    // MARK: - Components

    private let scrollView: NSScrollView
    private let contentView: NSStackView

    private var sourceButtons: [NSButton] = []
    private var filterCheckboxes: [String: NSButton] = [:]

    // MARK: - Initialization

    override init(frame frameRect: NSRect) {
        self.scrollView = NSScrollView()
        self.contentView = NSStackView()
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        self.scrollView = NSScrollView()
        self.contentView = NSStackView()
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor

        // Content stack
        contentView.orientation = .vertical
        contentView.alignment = .leading
        contentView.spacing = 8
        contentView.translatesAutoresizingMaskIntoConstraints = false
        contentView.edgeInsets = NSEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)

        // Scroll view
        scrollView.documentView = contentView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        addSubview(scrollView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),

            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor)
        ])
    }

    // MARK: - Public API

    /// Sets available sources.
    func setSources(_ sources: [String]) {
        // Remove existing source buttons
        sourceButtons.forEach { $0.removeFromSuperview() }
        sourceButtons.removeAll()

        // Add sources section header
        let header = createSectionHeader("Sources")
        contentView.addArrangedSubview(header)

        // Add source buttons
        for source in sources {
            let button = NSButton(title: source, target: self, action: #selector(sourceButtonClicked(_:)))
            button.bezelStyle = .recessed
            button.setButtonType(.pushOnPushOff)
            button.translatesAutoresizingMaskIntoConstraints = false
            button.widthAnchor.constraint(equalToConstant: 160).isActive = true

            sourceButtons.append(button)
            contentView.addArrangedSubview(button)
        }
    }

    /// Sets available filters.
    func setFilters(_ filters: [String]) {
        // Add filters section header
        let header = createSectionHeader("Filters")
        contentView.addArrangedSubview(header)

        // Add filter checkboxes
        for filter in filters {
            let checkbox = NSButton(checkboxWithTitle: filter, target: self, action: #selector(filterCheckboxToggled(_:)))
            checkbox.translatesAutoresizingMaskIntoConstraints = false
            checkbox.widthAnchor.constraint(equalToConstant: 160).isActive = true

            filterCheckboxes[filter] = checkbox
            contentView.addArrangedSubview(checkbox)
        }
    }

    /// Adds view mode buttons (LIST, GALLERY, TABLE).
    func addViewModeButtons(to composer: DefaultDisplayComposer) {
        // Add view modes section header
        let header = createSectionHeader("View")
        contentView.addArrangedSubview(header)

        // Create view mode buttons
        let viewModes: [(String, ViewMode)] = [
            ("LIST", .list),
            ("GALLERY", .gallery),
            ("TABLE", .table)
        ]

        for (title, mode) in viewModes {
            let button = NSButton(title: title, target: self, action: #selector(viewModeButtonClicked(_:)))
            button.bezelStyle = .recessed
            button.translatesAutoresizingMaskIntoConstraints = false
            button.widthAnchor.constraint(equalToConstant: 160).isActive = true
            button.tag = viewModes.firstIndex(where: { $0.0 == title }) ?? 0

            // Store composer reference for callback
            objc_setAssociatedObject(button, &AssociatedKeys.composer, composer, .OBJC_ASSOCIATION_RETAIN)

            contentView.addArrangedSubview(button)
        }
    }

    // MARK: - Private

    private func createSectionHeader(_ title: String) -> NSTextField {
        let label = NSTextField(labelWithString: title)
        label.font = .systemFont(ofSize: 11, weight: .semibold)
        label.textColor = .secondaryLabelColor
        return label
    }

    @objc private func sourceButtonClicked(_ sender: NSButton) {
        onSourceSelected?(sender.title)
    }

    @objc private func filterCheckboxToggled(_ sender: NSButton) {
        let filter = sender.title
        let enabled = sender.state == .on
        onFilterToggled?(filter, enabled)
    }

    @objc private func viewModeButtonClicked(_ sender: NSButton) {
        let modes: [ViewMode] = [.list, .gallery, .table]
        let index = sender.tag
        guard index >= 0 && index < modes.count else { return }
        let mode = modes[index]
        if let composer = objc_getAssociatedObject(sender, &AssociatedKeys.composer) as? DefaultDisplayComposer {
            composer.switchView(to: mode)
        }
    }
}
