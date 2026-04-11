import AppKit

/// Protocol for composing layouts with views.
///
/// DisplayComposer is the "glue" that assembles:
/// - A LayoutProtocol (structure) with
/// - A ViewProtocol (renderer)
///
/// It exposes a simple API for:
/// - Switching views at runtime
/// - Pushing content
/// - Handling selection
///
/// ## Usage
/// ```swift
/// let composer = DefaultDisplayComposer(layout: SearchLayout())
/// composer.switchView(to: .list)
/// composer.pushContent(items)
/// composer.onItemSelected = { item in ... }
/// ```
///
protocol DisplayComposer: AnyObject {
    /// The layout this composer manages.
    var layout: any LayoutProtocol { get }

    /// The currently active view mode.
    var currentViewMode: ViewMode { get }

    /// The root view to embed in a window/panel.
    var rootView: NSView { get }

    /// Pushes content to the active view.
    /// - Parameter items: Content to display
    func pushContent(_ items: [any DisplayContent])

    /// Switches to a different view mode.
    /// - Parameter mode: The view mode to switch to
    func switchView(to mode: ViewMode)

    /// Returns true if the composer has content.
    var hasContent: Bool { get }

    /// Returns the number of items currently displayed.
    var itemCount: Int { get }

    /// Clears all content.
    func clearContent()

    /// Called when an item is selected in the view.
    var onItemSelected: ((any DisplayContent) -> Void)? { get set }

    /// Called when content state changes.
    var onStateChanged: ((ContentState) -> Void)? { get set }
}

// MARK: - Default Implementations

extension DisplayComposer {
    var hasContent: Bool { itemCount > 0 }
}

// MARK: - Display Composer Factory

/// Factory for creating display composers.
enum ComposerFactory {
    /// Creates a display composer with SEARCH layout.
    ///
    /// - Parameters:
    ///   - initialMode: Initial view mode (default: .list)
    ///   - content: Initial content to display (optional)
    /// - Returns: Configured DisplayComposer
    static func search(
        initialMode: ViewMode = .list,
        content: [any DisplayContent] = []
    ) -> DefaultDisplayComposer {
        let layout = SearchLayoutView()
        let composer = DefaultDisplayComposer(layout: layout, initialMode: initialMode)
        if !content.isEmpty {
            composer.pushContent(content)
        }
        return composer
    }
}

// MARK: - View Protocols (Stubs for concrete implementations)

/// List view implementation (T06).
final class ListDisplayView: ViewProtocol {
    typealias Item = DisplayItem

    static let viewIdentifier = "list"

    let view: NSView = {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        return scrollView
    }()

    var onSelect: ((DisplayItem) -> Void)?
    var onRefresh: (() -> Void)?
    var onContextMenu: ((DisplayItem, NSPoint) -> Void)?

    func setContent(_ items: [DisplayItem]) {
        // TODO: Implement in T06
    }
}

/// Gallery view implementation (T07).
final class GalleryDisplayView: ViewProtocol {
    typealias Item = DisplayItem

    static let viewIdentifier = "gallery"

    let view: NSView = {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        return scrollView
    }()

    var onSelect: ((DisplayItem) -> Void)?
    var onRefresh: (() -> Void)?
    var onContextMenu: ((DisplayItem, NSPoint) -> Void)?

    func setContent(_ items: [DisplayItem]) {
        // TODO: Implement in T07
    }
}

/// Table view implementation (T08).
final class TableDisplayView: ViewProtocol {
    typealias Item = DisplayItem

    static let viewIdentifier = "table"

    let view: NSView = {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        return scrollView
    }()

    var onSelect: ((DisplayItem) -> Void)?
    var onRefresh: (() -> Void)?
    var onContextMenu: ((DisplayItem, NSPoint) -> Void)?

    func setContent(_ items: [DisplayItem]) {
        // TODO: Implement in T08
    }
}

// MARK: - Default Display Composer

/// Default implementation of DisplayComposer.
///
/// Manages layout-view assembly and provides a simple API
/// for content management and view switching.
final class DefaultDisplayComposer: DisplayComposer {
    let layout: any LayoutProtocol

    private(set) var currentViewMode: ViewMode = .list

    private var currentView: (any ViewProtocol)?
    private var viewCache: [ViewMode: any ViewProtocol] = [:]

    private let contentArea: NSView
    private var items: [any DisplayContent] = []

    // MARK: - Callbacks

    var onItemSelected: ((any DisplayContent) -> Void)?
    var onStateChanged: ((ContentState) -> Void)?

    // MARK: - Initialization

    init(layout: any LayoutProtocol, initialMode: ViewMode = .list) {
        self.layout = layout
        self.contentArea = layout.contentArea

        // Build initial view
        switchView(to: initialMode)
    }

    // MARK: - DisplayComposer

    var rootView: NSView {
        layout.containerView
    }

    func pushContent(_ newItems: [any DisplayContent]) {
        items = newItems
        typeErasedSetContent(currentView, items: newItems)

        if newItems.isEmpty {
            onStateChanged?(.empty)
        } else {
            onStateChanged?(.loaded(count: newItems.count))
        }
    }

    func switchView(to mode: ViewMode) {
        guard mode != currentViewMode || currentView == nil else { return }

        // Remove old view from content area
        currentView?.view.removeFromSuperview()

        // Get or create new view
        if let cached = viewCache[mode] {
            currentView = cached
        } else {
            let view = createView(for: mode)
            viewCache[mode] = view
            currentView = view
        }

        // Setup callbacks
        if let view = currentView {
            setupViewCallbacks(view)
        }

        // Add to content area
        if let v = currentView {
            v.view.translatesAutoresizingMaskIntoConstraints = false
            contentArea.addSubview(v.view)

            NSLayoutConstraint.activate([
                v.view.topAnchor.constraint(equalTo: contentArea.topAnchor),
                v.view.leadingAnchor.constraint(equalTo: contentArea.leadingAnchor),
                v.view.trailingAnchor.constraint(equalTo: contentArea.trailingAnchor),
                v.view.bottomAnchor.constraint(equalTo: contentArea.bottomAnchor)
            ])
        }

        // Push current content to new view
        if !items.isEmpty {
            typeErasedSetContent(currentView, items: items)
        }

        currentViewMode = mode
    }

    var itemCount: Int {
        items.count
    }

    func clearContent() {
        items = []
        typeErasedSetContent(currentView, items: [])
        onStateChanged?(.empty)
    }

    // MARK: - Private

    private func createView(for mode: ViewMode) -> any ViewProtocol {
        switch mode {
        case .list:
            return ListDisplayView()
        case .gallery:
            return GalleryDisplayView()
        case .table:
            return TableDisplayView()
        }
    }

    private func setupViewCallbacks(_ view: any ViewProtocol) {
        // Note: Using unsafeBitCast for now due to associated type constraints
        // This will be replaced with type-erased wrapper in future
    }

    /// Type-erased setContent for ViewProtocol existential.
    private func typeErasedSetContent(_ view: (any ViewProtocol)?, items: [any DisplayContent]) {
        guard let view = view else { return }
        if let list = view as? ListDisplayView {
            let displayItems = items.compactMap { $0 as? DisplayItem }
            list.setContent(displayItems)
        } else if let gallery = view as? GalleryDisplayView {
            let displayItems = items.compactMap { $0 as? DisplayItem }
            gallery.setContent(displayItems)
        } else if let table = view as? TableDisplayView {
            let displayItems = items.compactMap { $0 as? DisplayItem }
            table.setContent(displayItems)
        }
    }
}

// MARK: - Type-Erased Display Composer

/// Type-erased wrapper for DisplayComposer.
final class AnyDisplayComposer {
    private let _pushContent: ([any DisplayContent]) -> Void
    private let _switchView: (ViewMode) -> Void
    private let _clearContent: () -> Void
    private let _rootView: NSView
    private let _onItemSelected: ((any DisplayContent) -> Void)?

    var rootView: NSView { _rootView }
    var onItemSelected: ((any DisplayContent) -> Void)? {
        get { _onItemSelected }
        set { /* Not supported for type-erased */ }
    }

    init<C: DisplayComposer>(_ composer: C) {
        _rootView = composer.rootView
        _pushContent = composer.pushContent
        _switchView = composer.switchView
        _clearContent = composer.clearContent
        _onItemSelected = composer.onItemSelected
    }

    func pushContent(_ items: [any DisplayContent]) {
        _pushContent(items)
    }

    func switchView(to mode: ViewMode) {
        _switchView(mode)
    }

    func clearContent() {
        _clearContent()
    }
}
