import AppKit

/// Real vertical scrolling list view for displaying DisplayItem items.
///
/// Uses NSScrollView with NSCollectionView for performant rendering of items.
/// Each item row shows: icon, title, subtitle, and risk indicator.
final class ListDisplayView: NSObject, ViewProtocol {
    typealias Item = DisplayItem

    static let viewIdentifier = "list"

    // MARK: - Callbacks

    var onSelect: ((DisplayItem) -> Void)?
    var onRefresh: (() -> Void)?
    var onContextMenu: ((DisplayItem, NSPoint) -> Void)?

    // MARK: - Private State

    private var items: [DisplayItem] = []
    private var currentIndex: Int?

    // MARK: - UI Components

    private let scrollView: NSScrollView = {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.backgroundColor = .clear
        return scrollView
    }()

    private lazy var collectionView: NSCollectionView = {
        let collectionView = NSCollectionView()
        collectionView.backgroundColors = [.clear]
        collectionView.isSelectable = true
        collectionView.allowsEmptySelection = true
        collectionView.allowsMultipleSelection = false
        collectionView.dataSource = self
        collectionView.delegate = self
        return collectionView
    }()

    private lazy var collectionViewLayout: NSCollectionViewFlowLayout = {
        let layout = NSCollectionViewFlowLayout()
        layout.scrollDirection = .vertical
        layout.minimumInteritemSpacing = 0
        layout.minimumLineSpacing = 1
        layout.sectionInset = NSEdgeInsets(top: 8, left: 0, bottom: 8, right: 0)
        return layout
    }()

    var view: NSView {
        scrollView
    }

    // MARK: - Initialization

    override init() {
        super.init()
        setupCollectionView()
        setupScrollView()
    }

    private func setupCollectionView() {
        collectionView.collectionViewLayout = collectionViewLayout
        collectionView.register(
            ListItemView.self,
            forItemWithIdentifier: NSUserInterfaceItemIdentifier("ListItemView")
        )
    }

    private func setupScrollView() {
        scrollView.documentView = collectionView
        scrollView.hasHorizontalScroller = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
    }

    // MARK: - Keyboard Navigation

    private func moveSelection(by delta: Int) {
        guard !items.isEmpty else { return }

        let newIndex: Int
        if let current = currentIndex {
            newIndex = max(0, min(items.count - 1, current + delta))
        } else {
            newIndex = delta > 0 ? 0 : items.count - 1
        }

        selectIndex(newIndex)
    }

    private func confirmSelection() {
        guard let index = currentIndex, index < items.count else { return }
        onSelect?(items[index])
    }

    private func selectIndex(_ index: Int) {
        guard index >= 0 && index < items.count else { return }

        let previousIndex = currentIndex
        currentIndex = index

        var indexPathsToReload: [IndexPath] = []
        if let prev = previousIndex {
            indexPathsToReload.append(IndexPath(item: prev, section: 0))
        }
        indexPathsToReload.append(IndexPath(item: index, section: 0))

        collectionView.reloadItems(at: Set(indexPathsToReload))

        let indexPath = IndexPath(item: index, section: 0)
        collectionView.scrollToItems(at: [indexPath], scrollPosition: .nearestVerticalEdge)

        // Guard against unintended horizontal drift: keep list pinned to left.
        var origin = scrollView.contentView.bounds.origin
        if origin.x != 0 {
            origin.x = 0
            scrollView.contentView.scroll(to: origin)
            scrollView.reflectScrolledClipView(scrollView.contentView)
        }
    }

    // MARK: - ViewProtocol

    func setContent(_ items: [DisplayItem]) {
        self.items = items
        self.currentIndex = nil
        collectionView.reloadData()
    }

    func didSelectIndex(_ index: Int) {
        selectIndex(index)
    }

    var selectedIndex: Int? {
        currentIndex
    }

    var selectedItemFrameInView: NSRect? {
        guard let index = currentIndex else { return nil }
        let indexPath = IndexPath(item: index, section: 0)
        guard let attributes = collectionView.layoutAttributesForItem(at: indexPath) else { return nil }

        let frameInCollection = attributes.frame
        let frameInWindow = collectionView.convert(frameInCollection, to: nil)
        return scrollView.convert(frameInWindow, from: nil)
    }
}

// MARK: - NSCollectionViewDataSource

extension ListDisplayView: NSCollectionViewDataSource {
    func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int {
        items.count
    }

    func collectionView(
        _ collectionView: NSCollectionView,
        itemForRepresentedObjectAt indexPath: IndexPath
    ) -> NSCollectionViewItem {
        let item = collectionView.makeItem(
            withIdentifier: NSUserInterfaceItemIdentifier("ListItemView"),
            for: indexPath
        )

        guard let listItem = item as? ListItemView else {
            return item
        }

        let displayItem = items[indexPath.item]
        listItem.configure(with: displayItem, isSelected: indexPath.item == currentIndex)

        return listItem
    }
}

// MARK: - NSCollectionViewDelegate

extension ListDisplayView: NSCollectionViewDelegate {
    func collectionView(_ collectionView: NSCollectionView, didSelectItemsAt indexPaths: Set<IndexPath>) {
        guard let indexPath = indexPaths.first else { return }
        let index = indexPath.item

        currentIndex = index

        if index < items.count {
            onSelect?(items[index])
        }

        // Deselect visually so selection is handled by the delegate
        collectionView.deselectItems(at: indexPaths)
    }
}

// MARK: - NSCollectionViewDelegateFlowLayout

extension ListDisplayView: NSCollectionViewDelegateFlowLayout {
    func collectionView(
        _ collectionView: NSCollectionView,
        layout collectionViewLayout: NSCollectionViewLayout,
        sizeForItemAt indexPath: IndexPath
    ) -> NSSize {
        NSSize(width: collectionView.bounds.width, height: 56)
    }
}

// MARK: - ListItemView

final class ListItemView: NSCollectionViewItem {
    private let containerView: NSView = {
        let view = NSView()
        view.wantsLayer = true
        view.layer?.cornerRadius = 6
        return view
    }()

    private let iconView: NSImageView = {
        let imageView = NSImageView()
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.contentTintColor = .secondaryLabelColor
        return imageView
    }()

    private let titleLabel: NSTextField = {
        let label = NSTextField(labelWithString: "")
        label.font = .systemFont(ofSize: 13, weight: .medium)
        label.textColor = .labelColor
        label.lineBreakMode = .byTruncatingTail
        label.maximumNumberOfLines = 1
        return label
    }()

    private let subtitleLabel: NSTextField = {
        let label = NSTextField(labelWithString: "")
        label.font = .systemFont(ofSize: 11)
        label.textColor = .secondaryLabelColor
        label.lineBreakMode = .byTruncatingTail
        label.maximumNumberOfLines = 1
        return label
    }()

    private let riskIndicator: NSImageView = {
        let imageView = NSImageView()
        imageView.imageScaling = .scaleProportionallyDown
        return imageView
    }()

    private let argumentCountBadge: NSTextField = {
        let label = NSTextField(labelWithString: "")
        label.font = .systemFont(ofSize: 10, weight: .semibold)
        label.textColor = .secondaryLabelColor
        label.alignment = .center
        label.wantsLayer = true
        label.layer?.cornerRadius = 8
        label.layer?.backgroundColor = NSColor.quaternaryLabelColor.withAlphaComponent(0.2).cgColor
        label.isHidden = true
        return label
    }()

    private let stackView: NSStackView = {
        let stack = NSStackView()
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 12
        return stack
    }()

    private let textStackView: NSStackView = {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 2
        return stack
    }()

    private let rightStackView: NSStackView = {
        let stack = NSStackView()
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 6
        return stack
    }()

    override func loadView() {
        view = NSView()
        view.wantsLayer = true
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupViews()
    }

    private func setupViews() {
        view.addSubview(containerView)
        containerView.addSubview(stackView)

        // Icon on the left
        stackView.addArrangedSubview(iconView)

        // Text stack (title + subtitle) in the middle
        textStackView.addArrangedSubview(titleLabel)
        textStackView.addArrangedSubview(subtitleLabel)
        stackView.addArrangedSubview(textStackView)

        // Right side metadata (arguments badge + risk)
        rightStackView.addArrangedSubview(argumentCountBadge)
        rightStackView.addArrangedSubview(riskIndicator)
        stackView.addArrangedSubview(rightStackView)

        // Set fixed sizes
        iconView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 28),
            iconView.heightAnchor.constraint(equalToConstant: 28)
        ])

        riskIndicator.translatesAutoresizingMaskIntoConstraints = false
        argumentCountBadge.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            riskIndicator.widthAnchor.constraint(equalToConstant: 16),
            riskIndicator.heightAnchor.constraint(equalToConstant: 16),
            argumentCountBadge.widthAnchor.constraint(greaterThanOrEqualToConstant: 16),
            argumentCountBadge.heightAnchor.constraint(equalToConstant: 16)
        ])

        // Layout container and stack
        containerView.translatesAutoresizingMaskIntoConstraints = false
        stackView.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            containerView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            containerView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            containerView.topAnchor.constraint(equalTo: view.topAnchor),
            containerView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stackView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 12),
            stackView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -12),
            stackView.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),

            textStackView.widthAnchor.constraint(lessThanOrEqualToConstant: 300)
        ])
    }

    func configure(with item: DisplayItem, isSelected: Bool) {
        titleLabel.stringValue = item.displayTitle
        subtitleLabel.stringValue = item.displaySubtitle ?? ""
        if let image = NSImage(systemSymbolName: item.displayIconName, accessibilityDescription: item.displayTitle) {
            iconView.image = image
        }

        let argumentsCount = item.recipe.inputs.count
        if argumentsCount > 0 {
            argumentCountBadge.stringValue = "\(argumentsCount)"
            argumentCountBadge.isHidden = false
        } else {
            argumentCountBadge.isHidden = true
        }

        // When a recipe with arguments is selected, the inline argument controls
        // are rendered over the row. Reduce visual collisions with row metadata.
        let suppressMetadataForInlineOverlay = isSelected && argumentsCount > 0
        titleLabel.isHidden = suppressMetadataForInlineOverlay
        subtitleLabel.isHidden = suppressMetadataForInlineOverlay || item.displaySubtitle == nil
        rightStackView.isHidden = suppressMetadataForInlineOverlay

        // Configure risk indicator
        let riskLevel = item.displayMetadata.riskLevel
        if let riskImage = NSImage(systemSymbolName: riskLevel.iconName, accessibilityDescription: riskLevel.rawValue) {
            riskIndicator.image = riskImage
            switch riskLevel {
            case .safe:
                riskIndicator.contentTintColor = NSColor.systemGreen
            case .confirm:
                riskIndicator.contentTintColor = NSColor.systemOrange
            case .danger:
                riskIndicator.contentTintColor = NSColor.systemRed
            }
        }

        // Visual selection state
        if isSelected {
            containerView.layer?.backgroundColor = NSColor.selectedContentBackgroundColor.withAlphaComponent(0.3).cgColor
            titleLabel.textColor = .controlAccentColor
        } else {
            containerView.layer?.backgroundColor = NSColor.clear.cgColor
            titleLabel.textColor = .labelColor
        }
    }

    override var isSelected: Bool {
        didSet {
            updateSelectionAppearance()
        }
    }

    private func updateSelectionAppearance() {
        if isSelected {
            containerView.layer?.backgroundColor = NSColor.selectedContentBackgroundColor.withAlphaComponent(0.3).cgColor
            titleLabel.textColor = .controlAccentColor
        } else {
            containerView.layer?.backgroundColor = NSColor.clear.cgColor
            titleLabel.textColor = .labelColor
        }
    }
}
