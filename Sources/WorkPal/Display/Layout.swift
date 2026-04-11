import AppKit

/// Protocol for display layouts (structure containers).
///
/// A layout defines WHERE content is placed on screen. Views render data INTO
/// the layout's content area.
///
/// ## Usage
/// ```swift
/// class MyLayout: LayoutProtocol {
///     var contentArea: NSView { contentContainerView }
///     var navigationArea: NSView? { navPanelView }
///     var primaryResponder: NSView { searchField }
///
///     func buildLayout() { /* setup views */ }
/// }
/// ```
///
/// ## Layout Types
/// - SEARCH: search bar + nav panel + content area (Phase 1)
/// - SPLIT: vertical split (future)
/// - TABS: tabbed content (future)
///
protocol LayoutProtocol: AnyObject {
    associatedtype ContentView: NSView

    /// Unique identifier for this layout type.
    /// Used for layout switching and serialization.
    static var layoutIdentifier: String { get }

    /// Returns the main content area where DisplayContent will be rendered.
    /// Views plug into this area to show their data.
    var contentArea: NSView { get }

    /// Optional navigation panel for filters/sources/categories.
    /// Return nil if layout has no navigation.
    var navigationArea: NSView? { get }

    /// Returns the view that should receive keyboard focus on activation.
    /// Typically the search field or first interactive element.
    var primaryResponder: NSView { get }

    /// Optional header area for search bar or breadcrumbs.
    /// Return nil if layout has no header.
    var headerArea: NSView? { get }

    /// Optional footer area for status bar or actions.
    /// Return nil if layout has no footer.
    var footerArea: NSView? { get }

    /// Updates the layout structure (add/remove areas).
    /// Called once during layout initialization.
    func buildLayout()
}

// MARK: - Layout Type Identifiers

enum LayoutType: String, CaseIterable {
    /// Single search bar + nav panel + content (Raycast-style).
    case search = "search"

    /// Vertical split panel layout (future).
    case split = "split"

    /// Tabbed content layout (future).
    case tabs = "tabs"

    /// Modal overlay layout (future).
    case modal = "modal"
}

// MARK: - Search Layout Definition

/// SEARCH layout structure:
/// ┌─────────────────────────────────────┐
/// │ HEADER: Search bar                  │
/// ├──────────┬──────────────────────────┤
/// │ NAV:     │ CONTENT:                 │
/// │ Sources  │ View renders here        │
/// │ Filters  │                          │
/// │          │                          │
/// └──────────┴──────────────────────────┘
///
/// Dimensions (can be customized):
/// - Header height: 48pt
/// - Navigation width: 180pt
/// - Minimum content width: 400pt
final class SearchLayout: LayoutProtocol {
    typealias ContentView = NSView

    static let layoutIdentifier = "search"

    // MARK: - Layout Dimensions

    /// Default header height for search bar area.
    static let defaultHeaderHeight: CGFloat = 48

    /// Default navigation panel width.
    static let defaultNavigationWidth: CGFloat = 180

    /// Minimum content area width.
    static let defaultMinContentWidth: CGFloat = 400

    // MARK: - Container Views

    /// Main container holding all layout areas.
    let containerView: NSView

    /// Header area with search bar.
    let headerView: NSView

    /// Navigation panel for sources/filters.
    let navigationView: NSView

    /// Content area where views render their data.
    let contentView: NSView

    /// Footer area for status/info.
    let footerView: NSView?

    // MARK: - LayoutProtocol Conformance

    var contentArea: NSView { contentView }
    var navigationArea: NSView? { navigationView }
    var primaryResponder: NSView { headerView }
    var headerArea: NSView? { headerView }
    var footerArea: NSView? { footerView }

    // MARK: - Initialization

    /// Creates a SEARCH layout with default dimensions.
    init() {
        self.containerView = NSView()
        self.headerView = NSView()
        self.navigationView = NSView()
        self.contentView = NSView()
        self.footerView = nil

        containerView.addSubview(headerView)
        containerView.addSubview(navigationView)
        containerView.addSubview(contentView)

        buildLayout()
    }

    /// Creates a SEARCH layout with custom dimensions.
    init(headerHeight: CGFloat, navigationWidth: CGFloat, hasFooter: Bool = false) {
        self.containerView = NSView()
        self.headerView = NSView()
        self.navigationView = NSView()
        self.contentView = NSView()
        self.footerView = hasFooter ? NSView() : nil

        containerView.addSubview(headerView)
        containerView.addSubview(navigationView)
        containerView.addSubview(contentView)
        if let footer = footerView {
            containerView.addSubview(footer)
        }

        applyConstraints(headerHeight: headerHeight, navigationWidth: navigationWidth)
    }

    // MARK: - LayoutProtocol

    func buildLayout() {
        applyConstraints(
            headerHeight: SearchLayout.defaultHeaderHeight,
            navigationWidth: SearchLayout.defaultNavigationWidth
        )
    }

    // MARK: - Private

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
            contentView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
        ])
    }
}

// MARK: - Convenience Extensions

extension LayoutProtocol {
    /// Returns true if this layout has a navigation area.
    var hasNavigation: Bool { navigationArea != nil }

    /// Returns true if this layout has a header area.
    var hasHeader: Bool { headerArea != nil }

    /// Returns true if this layout has a footer area.
    var hasFooter: Bool { footerArea != nil }
}
