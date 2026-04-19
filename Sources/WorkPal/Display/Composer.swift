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
/// let composer = ComposerFactory.search()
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

    /// Moves keyboard selection in the active view.
    func moveSelection(delta: Int)

    /// Activates currently selected item.
    func activateSelection()

    /// Called when an item is selected in the view.
    var onItemSelected: ((any DisplayContent) -> Void)? { get set }

    /// Called when content state changes.
    var onStateChanged: ((ContentState) -> Void)? { get set }

    /// Called when an item is highlighted/selected for preview (not activated).
    /// Fired on keyboard navigation, auto-select on keystroke, and single click.
    /// Distinct from onItemSelected which fires on activation (Enter/double-click).
    var onPreviewRequested: ((any DisplayContent) -> Void)? { get set }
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

    /// Creates a display composer with BROWSER split layout.
    static func browser(
        initialMode: ViewMode = .list,
        content: [any DisplayContent] = []
    ) -> DefaultDisplayComposer {
        let layout = BrowserLayoutView()
        let composer = DefaultDisplayComposer(layout: layout, initialMode: initialMode)
        if !content.isEmpty {
            composer.pushContent(content)
        }
        return composer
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
    var onPreviewRequested: ((any DisplayContent) -> Void)?

    // MARK: - Initialization

    init(layout: any LayoutProtocol, initialMode: ViewMode = .list) {
        self.layout = layout
        self.contentArea = layout.contentArea

        // Setup keyboard shortcut handling
        setupKeyboardShortcuts()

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
            currentView?.didSelectIndex(0)
            if !newItems.isEmpty {
                onPreviewRequested?(newItems[0])
            }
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
            currentView?.didSelectIndex(0)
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

    func moveSelection(delta: Int) {
        guard !items.isEmpty, delta != 0 else { return }
        guard let view = currentView else { return }

        let current = view.selectedIndex
        let next: Int
        if let current {
            next = max(0, min(items.count - 1, current + delta))
        } else {
            next = delta > 0 ? 0 : items.count - 1
        }

        view.didSelectIndex(next)
        if next < items.count {
            onPreviewRequested?(items[next])
        }
    }

    func activateSelection() {
        guard !items.isEmpty else { return }
        guard let view = currentView else { return }

        let index = view.selectedIndex ?? 0
        guard index >= 0 && index < items.count else { return }

        if view.selectedIndex == nil {
            view.didSelectIndex(index)
        }
        onItemSelected?(items[index])
    }

    var selectedItem: (any DisplayContent)? {
        guard !items.isEmpty else { return nil }
        let index = currentView?.selectedIndex ?? 0
        guard index >= 0 && index < items.count else { return nil }
        return items[index]
    }

    var selectedItemFrameInRootView: NSRect? {
        guard let currentView, let frame = currentView.selectedItemFrameInView else { return nil }
        return currentView.view.convert(frame, to: rootView)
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
        // Wire up selection callback
        if let list = view as? ListDisplayView {
            list.onSelect = { [weak self] item in
                self?.onItemSelected?(item)
            }
        } else if let gallery = view as? GalleryDisplayView {
            gallery.onSelect = { [weak self] item in
                self?.onItemSelected?(item)
            }
        } else if let table = view as? TableDisplayView {
            table.onSelect = { [weak self] item in
                self?.onItemSelected?(item)
            }
        }
    }

    private func setupKeyboardShortcuts() {
        // View switching handled via window.keyDown monitoring
        // Subclasses or consumers can override this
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
    private let _moveSelection: (Int) -> Void
    private let _activateSelection: () -> Void
    private let _rootView: NSView
    private let _onItemSelected: ((any DisplayContent) -> Void)?

    var rootView: NSView { _rootView }
    var onItemSelected: ((any DisplayContent) -> Void)? {
        get { _onItemSelected }
    }

    var onPreviewRequested: ((any DisplayContent) -> Void)?

    init<C: DisplayComposer>(_ composer: C) {
        _rootView = composer.rootView
        _pushContent = composer.pushContent
        _switchView = composer.switchView
        _clearContent = composer.clearContent
        _moveSelection = composer.moveSelection
        _activateSelection = composer.activateSelection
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

    func moveSelection(delta: Int) {
        _moveSelection(delta)
    }

    func activateSelection() {
        _activateSelection()
    }
}

// MARK: - View Switcher Helper

/// Helper to handle keyboard shortcuts for view switching.
final class ViewSwitcher {
    private weak var composer: DefaultDisplayComposer?

    init(composer: DefaultDisplayComposer) {
        self.composer = composer
    }

    /// Handles Cmd+1/2/3 for view switching.
    /// Call this from keyDown handler.
    func handleKeyDown(event: NSEvent) -> Bool {
        guard event.modifierFlags.contains(.command) else { return false }

        switch event.charactersIgnoringModifiers {
        case "1":
            composer?.switchView(to: .list)
            return true
        case "2":
            composer?.switchView(to: .gallery)
            return true
        case "3":
            composer?.switchView(to: .table)
            return true
        default:
            return false
        }
    }
}
