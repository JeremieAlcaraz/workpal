import AppKit

/// Protocol for display views (data renderers).
///
/// A view defines HOW content is displayed within a layout's content area.
/// Views receive DisplayContent items and render them according to their mode.
///
/// ## Usage
/// ```swift
/// class MyView: ViewProtocol {
///     var view: NSView { scrollView }
///     var onSelect: ((DisplayItem) -> Void)?
///     var onRefresh: (() -> Void)?
///
///     func setContent(_ items: [DisplayItem]) { /* render */ }
/// }
/// ```
///
/// ## View Types
/// - LIST: vertical scrolling list (Phase 1)
/// - GALLERY: card grid layout (Phase 1)
/// - TABLE: columnar data display (Phase 1)
///
protocol ViewProtocol: AnyObject {
    /// The type of item this view displays.
    /// Must conform to DisplayContent.
    associatedtype Item: DisplayContent

    /// Unique identifier for this view type.
    /// Used for view switching and serialization.
    static var viewIdentifier: String { get }

    /// The NSView to embed in layout's contentArea.
    var view: NSView { get }

    /// Updates the view with new content.
    /// Called when DisplayComposer pushes new items.
    /// - Parameter items: Array of DisplayContent to render
    func setContent(_ items: [Item])

    /// Callback when user selects an item.
    /// Set by DisplayComposer to handle selection.
    var onSelect: ((Item) -> Void)? { get set }

    /// Callback when user requests content refresh.
    /// Set by DisplayComposer to trigger re-fetch.
    var onRefresh: (() -> Void)? { get set }

    /// Callback when user requests context menu.
    /// Set by DisplayComposer to show actions.
    var onContextMenu: ((Item, NSPoint) -> Void)? { get set }

    /// Notifies the view that keyboard navigation occurred.
    /// index: new selected index in the current content
    func didSelectIndex(_ index: Int)

    /// Returns current selection index.
    /// Returns nil if no selection.
    var selectedIndex: Int? { get }

    /// Returns selected item frame in the view coordinate space when available.
    var selectedItemFrameInView: NSRect? { get }
}

// MARK: - View Mode Identifiers

/// Available view modes for displaying content.
enum ViewMode: String, CaseIterable, Sendable {
    /// Vertical scrolling list.
    case list = "list"

    /// Card grid layout.
    case gallery = "gallery"

    /// Columnar data display.
    case table = "table"

    /// Display name for UI.
    var displayName: String {
        switch self {
        case .list:   return "List"
        case .gallery: return "Gallery"
        case .table:  return "Table"
        }
    }

    /// SF Symbol icon name for toolbar.
    var iconName: String {
        switch self {
        case .list:   return "list.bullet"
        case .gallery: return "square.grid.2x2"
        case .table:  return "tablecells"
        }
    }

    /// Keyboard shortcut for switching to this mode.
    /// Format: "⌘1", "⌘2", etc.
    var shortcut: String {
        switch self {
        case .list:   return "⌘1"
        case .gallery: return "⌘2"
        case .table:  return "⌘3"
        }
    }
}

// MARK: - Default Implementations

extension ViewProtocol {
    /// Default implementation: no-op.
    /// Override if view supports keyboard navigation.
    func didSelectIndex(_ index: Int) {
        // Override to handle keyboard navigation
    }

    /// Default implementation: no selection.
    var selectedIndex: Int? {
        nil
    }

    var selectedItemFrameInView: NSRect? {
        nil
    }
}

// MARK: - Content State

/// Represents the current state of view content.
enum ContentState: Equatable {
    /// No content loaded yet.
    case empty

    /// Content is loading.
    case loading

    /// Content loaded successfully.
    case loaded(count: Int)

    /// Error occurred while loading.
    case error(String)

    /// No results match the current filter.
    case noResults
}

// MARK: - View Configuration

/// Configuration hints for view implementations.
struct ViewConfiguration {
    /// Maximum items to display before virtualization.
    /// nil = no limit
    let maxItems: Int?

    /// Enable keyboard navigation.
    let keyboardNavigation: Bool

    /// Enable multi-selection.
    let multiSelection: Bool

    /// Default configuration.
    static let `default` = ViewConfiguration(
        maxItems: nil,
        keyboardNavigation: true,
        multiSelection: false
    )

    /// Configuration for LIST view.
    static let list = ViewConfiguration(
        maxItems: nil,
        keyboardNavigation: true,
        multiSelection: false
    )

    /// Configuration for GALLERY view.
    static let gallery = ViewConfiguration(
        maxItems: 100,
        keyboardNavigation: true,
        multiSelection: false
    )

    /// Configuration for TABLE view.
    static let table = ViewConfiguration(
        maxItems: nil,
        keyboardNavigation: true,
        multiSelection: true
    )
}
