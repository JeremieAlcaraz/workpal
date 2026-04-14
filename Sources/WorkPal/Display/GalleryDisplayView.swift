import AppKit

// MARK: - Gallery Layout Constants

private enum GalleryLayout {
    static let itemMinWidth: CGFloat = 200
    static let itemMaxWidth: CGFloat = 320
    static let itemHeight: CGFloat = 140
    static let itemSpacing: CGFloat = 16
    static let sectionInsets = NSEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)

    static let cardPadding: CGFloat = 12
    static let cardCornerRadius: CGFloat = 10
    static let iconSize: CGFloat = 32
    static let tagHeight: CGFloat = 20
    static let tagSpacing: CGFloat = 6
}

// MARK: - Gallery Display View

/// Card grid gallery view for displaying DisplayItem items.
///
/// Renders items as a responsive grid of cards with icon, title, subtitle,
/// risk badge, and tags. Supports selection and context menu interactions.
final class GalleryDisplayView: NSObject, ViewProtocol {
    typealias Item = DisplayItem

    static let viewIdentifier = "gallery"

    let scrollView: NSScrollView
    private let collectionView: NSCollectionView
    private let emptyStateLabel = NSTextField(labelWithString: "No items to display")

    private var items: [DisplayItem] = []
    private var selectedIndices: Set<Int> = []
    private var layoutInvalidationTimer: Timer?

    private var suppressSelectionCallback = false
    var onSelect: ((DisplayItem) -> Void)?
    var onRefresh: (() -> Void)?
    var onContextMenu: ((DisplayItem, NSPoint) -> Void)?

    var view: NSView { scrollView }

    // MARK: - Initialization

    override init() {
        scrollView = NSScrollView(frame: .zero)
        collectionView = NSCollectionView(frame: .zero)

        super.init()

        setupScrollView()
        setupCollectionView()
        setupEmptyState()
    }

    private func setupScrollView() {
        scrollView.documentView = collectionView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.backgroundColor = .clear
        scrollView.autoresizingMask = [.width, .height]

        scrollView.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(boundsDidChange),
            name: NSView.boundsDidChangeNotification,
            object: scrollView.contentView
        )
    }

    private func setupCollectionView() {
        let flowLayout = NSCollectionViewFlowLayout()
        flowLayout.minimumInteritemSpacing = GalleryLayout.itemSpacing
        flowLayout.minimumLineSpacing = GalleryLayout.itemSpacing
        flowLayout.sectionInset = GalleryLayout.sectionInsets
        flowLayout.scrollDirection = .vertical

        collectionView.collectionViewLayout = flowLayout
        collectionView.backgroundColors = [.clear]
        collectionView.isSelectable = true
        collectionView.allowsMultipleSelection = false
        collectionView.delegate = self
        collectionView.dataSource = self

        collectionView.register(
            GalleryItemCell.self,
            forItemWithIdentifier: GalleryItemCell.identifier
        )

        collectionView.layer?.backgroundColor = NSColor.clear.cgColor
    }

    private func setupEmptyState() {
        emptyStateLabel.font = NSFont.systemFont(ofSize: 16, weight: .medium)
        emptyStateLabel.textColor = CatppuccinFrappeTheme.subtext0.withAlphaComponent(0.7)
        emptyStateLabel.alignment = .center
        emptyStateLabel.isHidden = true
        scrollView.addSubview(emptyStateLabel)
    }

    @objc private func boundsDidChange(_ notification: Notification) {
        layoutInvalidationTimer?.invalidate()
        layoutInvalidationTimer = Timer.scheduledTimer(
            withTimeInterval: 0.1,
            repeats: false
        ) { [weak self] _ in
            self?.invalidateLayout()
        }
    }

    private func invalidateLayout() {
        guard let flowLayout = collectionView.collectionViewLayout as? NSCollectionViewFlowLayout else { return }

        let availableWidth = scrollView.contentView.bounds.width - GalleryLayout.sectionInsets.left - GalleryLayout.sectionInsets.right
        let columns = max(1, Int(floor((availableWidth + GalleryLayout.itemSpacing) / (GalleryLayout.itemMinWidth + GalleryLayout.itemSpacing))))
        let itemWidth = (availableWidth - CGFloat(columns - 1) * GalleryLayout.itemSpacing) / CGFloat(columns)

        flowLayout.itemSize = NSSize(
            width: min(max(itemWidth, GalleryLayout.itemMinWidth), GalleryLayout.itemMaxWidth),
            height: GalleryLayout.itemHeight
        )

        collectionView.collectionViewLayout?.invalidateLayout()
    }

    // MARK: - ViewProtocol

    func setContent(_ items: [DisplayItem]) {
        self.items = items
        selectedIndices.removeAll()
        collectionView.reloadData()
        updateEmptyState()
        invalidateLayout()
    }

    func didSelectIndex(_ index: Int) {
        guard index >= 0, index < items.count else { return }
        suppressSelectionCallback = true
        let indexPath = IndexPath(item: index, section: 0)
        collectionView.selectItems(at: [indexPath], scrollPosition: .centeredVertically)
        selectedIndices = [index]
    }

    var selectedIndex: Int? {
        guard let indexPath = collectionView.selectionIndexPaths.first else { return nil }
        return indexPath.item
    }

    // MARK: - Private

    private func updateEmptyState() {
        let isEmpty = items.isEmpty
        emptyStateLabel.isHidden = !isEmpty
        collectionView.isHidden = isEmpty

        if isEmpty {
            emptyStateLabel.frame = scrollView.bounds.insetBy(dx: 20, dy: 20)
        }
    }
}

// MARK: - NSCollectionViewDataSource

extension GalleryDisplayView: NSCollectionViewDataSource {
    func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int {
        items.count
    }

    func collectionView(_ collectionView: NSCollectionView, itemForRepresentedObjectAt indexPath: IndexPath) -> NSCollectionViewItem {
        let cell = collectionView.makeItem(
            withIdentifier: GalleryItemCell.identifier,
            for: indexPath
        ) as! GalleryItemCell

        let item = items[indexPath.item]
        cell.configure(with: item)
        cell.onContextMenu = { [weak self] item, point in
            self?.onContextMenu?(item, point)
        }

        return cell
    }
}

// MARK: - NSCollectionViewDelegate

extension GalleryDisplayView: NSCollectionViewDelegate {
    func collectionView(_ collectionView: NSCollectionView, didSelectItemsAt indexPaths: Set<IndexPath>) {
        if suppressSelectionCallback {
            suppressSelectionCallback = false
            return
        }
        guard let indexPath = indexPaths.first else { return }
        let index = indexPath.item
        selectedIndices = [index]
        onSelect?(items[index])
    }
}

// MARK: - Gallery Item Cell

private final class GalleryItemCell: NSCollectionViewItem {
    static let identifier = NSUserInterfaceItemIdentifier("GalleryItemCell")

    var onContextMenu: ((DisplayItem, NSPoint) -> Void)?

    private let containerView = NSView()
    private let iconView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let subtitleLabel = NSTextField(labelWithString: "")
    private let riskBadge = NSView()
    private let riskIcon = NSImageView()
    private let tagsStackView = NSStackView()
    private let selectionOverlay = NSView()

    private var displayItem: DisplayItem?
    private var trackingArea: NSTrackingArea?
    private var trackingAreaOwner: GalleryItemCellTrackingHandler?

    override func loadView() {
        view = NSView()
        view.wantsLayer = true
        setupViews()
        setupConstraints()
        setupTrackingHandler()
    }

    private func setupViews() {
        // Container with rounded corners and shadow
        containerView.wantsLayer = true
        containerView.layer?.backgroundColor = CatppuccinFrappeTheme.base.cgColor
        containerView.layer?.cornerRadius = GalleryLayout.cardCornerRadius
        containerView.layer?.shadowColor = NSColor.black.cgColor
        containerView.layer?.shadowOpacity = 0.3
        containerView.layer?.shadowOffset = CGSize(width: 0, height: 2)
        containerView.layer?.shadowRadius = 6
        view.addSubview(containerView)

        // Icon
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.contentTintColor = CatppuccinFrappeTheme.blue
        containerView.addSubview(iconView)

        // Title
        titleLabel.font = NSFont.systemFont(ofSize: 14, weight: .semibold)
        titleLabel.textColor = CatppuccinFrappeTheme.text
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.maximumNumberOfLines = 1
        containerView.addSubview(titleLabel)

        // Subtitle
        subtitleLabel.font = NSFont.systemFont(ofSize: 11, weight: .regular)
        subtitleLabel.textColor = CatppuccinFrappeTheme.subtext0
        subtitleLabel.lineBreakMode = .byTruncatingTail
        subtitleLabel.maximumNumberOfLines = 2
        containerView.addSubview(subtitleLabel)

        // Risk badge
        riskBadge.wantsLayer = true
        riskBadge.layer?.cornerRadius = 4
        containerView.addSubview(riskBadge)

        riskIcon.imageScaling = .scaleProportionallyUpOrDown
        riskIcon.contentTintColor = .white
        riskBadge.addSubview(riskIcon)

        // Tags stack
        tagsStackView.orientation = .horizontal
        tagsStackView.spacing = GalleryLayout.tagSpacing
        tagsStackView.alignment = .centerY
        containerView.addSubview(tagsStackView)

        // Selection overlay
        selectionOverlay.wantsLayer = true
        selectionOverlay.layer?.backgroundColor = CatppuccinFrappeTheme.blue.withAlphaComponent(0.15).cgColor
        selectionOverlay.layer?.cornerRadius = GalleryLayout.cardCornerRadius
        selectionOverlay.layer?.borderColor = CatppuccinFrappeTheme.blue.cgColor
        selectionOverlay.layer?.borderWidth = 1.5
        selectionOverlay.isHidden = true
        containerView.addSubview(selectionOverlay)
    }

    private func setupConstraints() {
        containerView.translatesAutoresizingMaskIntoConstraints = false
        iconView.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        riskBadge.translatesAutoresizingMaskIntoConstraints = false
        riskIcon.translatesAutoresizingMaskIntoConstraints = false
        tagsStackView.translatesAutoresizingMaskIntoConstraints = false
        selectionOverlay.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            // Container fills view
            containerView.topAnchor.constraint(equalTo: view.topAnchor),
            containerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            containerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            containerView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            // Selection overlay fills container
            selectionOverlay.topAnchor.constraint(equalTo: containerView.topAnchor),
            selectionOverlay.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            selectionOverlay.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            selectionOverlay.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),

            // Icon (top-left)
            iconView.topAnchor.constraint(equalTo: containerView.topAnchor, constant: GalleryLayout.cardPadding),
            iconView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: GalleryLayout.cardPadding),
            iconView.widthAnchor.constraint(equalToConstant: GalleryLayout.iconSize),
            iconView.heightAnchor.constraint(equalToConstant: GalleryLayout.iconSize),

            // Risk badge (next to icon)
            riskBadge.centerYAnchor.constraint(equalTo: iconView.centerYAnchor),
            riskBadge.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 8),
            riskBadge.widthAnchor.constraint(greaterThanOrEqualToConstant: 24),
            riskBadge.heightAnchor.constraint(equalToConstant: 18),

            riskIcon.centerXAnchor.constraint(equalTo: riskBadge.centerXAnchor),
            riskIcon.centerYAnchor.constraint(equalTo: riskBadge.centerYAnchor),
            riskIcon.widthAnchor.constraint(equalToConstant: 12),
            riskIcon.heightAnchor.constraint(equalToConstant: 12),

            // Title
            titleLabel.topAnchor.constraint(equalTo: iconView.bottomAnchor, constant: 8),
            titleLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: GalleryLayout.cardPadding),
            titleLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -GalleryLayout.cardPadding),

            // Subtitle
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            subtitleLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: GalleryLayout.cardPadding),
            subtitleLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -GalleryLayout.cardPadding),

            // Tags (bottom)
            tagsStackView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: GalleryLayout.cardPadding),
            tagsStackView.trailingAnchor.constraint(lessThanOrEqualTo: containerView.trailingAnchor, constant: -GalleryLayout.cardPadding),
            tagsStackView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -GalleryLayout.cardPadding),
            tagsStackView.heightAnchor.constraint(equalToConstant: GalleryLayout.tagHeight)
        ])
    }

    private func setupTrackingHandler() {
        trackingAreaOwner = GalleryItemCellTrackingHandler(cell: self)
    }

    override var isSelected: Bool {
        didSet {
            selectionOverlay.isHidden = !isSelected
        }
    }

    func configure(with item: DisplayItem) {
        self.displayItem = item

        titleLabel.stringValue = item.displayTitle
        subtitleLabel.stringValue = item.displaySubtitle ?? ""

        if let icon = NSImage(systemSymbolName: item.displayIconName, accessibilityDescription: nil) {
            iconView.image = icon
        }

        configureRiskBadge(level: item.displayMetadata.riskLevel)
        configureTags(item.displayMetadata.tags)
    }

    private func configureRiskBadge(level: DisplayRiskLevel) {
        let color: NSColor
        switch level {
        case .safe:
            color = CatppuccinFrappeTheme.green
        case .confirm:
            color = NSColor.systemOrange
        case .danger:
            color = NSColor.systemRed
        }

        riskBadge.layer?.backgroundColor = color.withAlphaComponent(0.2).cgColor
        riskIcon.image = NSImage(systemSymbolName: level.iconName, accessibilityDescription: nil)
        riskIcon.contentTintColor = color

        riskBadge.isHidden = false
    }

    private func configureTags(_ tags: [String]) {
        // Remove existing tag views
        tagsStackView.arrangedSubviews.forEach { $0.removeFromSuperview() }

        // Limit to first 3 tags
        for tag in tags.prefix(3) {
            let tagView = createTagView(text: tag)
            tagsStackView.addArrangedSubview(tagView)
        }

        tagsStackView.isHidden = tags.isEmpty
    }

    private func createTagView(text: String) -> NSView {
        let container = NSView()
        container.wantsLayer = true
        container.layer?.backgroundColor = CatppuccinFrappeTheme.mauve.withAlphaComponent(0.2).cgColor
        container.layer?.cornerRadius = 4

        let label = NSTextField(labelWithString: text)
        label.font = NSFont.systemFont(ofSize: 10, weight: .medium)
        label.textColor = CatppuccinFrappeTheme.mauve
        label.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 2),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -2),
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 6),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -6)
        ])

        return container
    }

    func handleRightMouseDown(with event: NSEvent) {
        guard let item = displayItem else { return }
        let point = view.convert(event.locationInWindow, from: nil)
        onContextMenu?(item, point)
    }

    func updateTrackingAreas() {
        if let existing = trackingArea {
            view.removeTrackingArea(existing)
        }

        trackingArea = NSTrackingArea(
            rect: view.bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow],
            owner: trackingAreaOwner!,
            userInfo: nil
        )
        view.addTrackingArea(trackingArea!)
    }

    func handleMouseEntered() {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            containerView.layer?.shadowOpacity = 0.5
        }
    }

    func handleMouseExited() {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            containerView.layer?.shadowOpacity = 0.3
        }
    }
}

// MARK: - Tracking Handler

private final class GalleryItemCellTrackingHandler: NSObject {
    private weak var cell: GalleryItemCell?

    init(cell: GalleryItemCell) {
        self.cell = cell
        super.init()
    }

    @objc func mouseEntered(with event: NSEvent) {
        cell?.handleMouseEntered()
    }

    @objc func mouseExited(with event: NSEvent) {
        cell?.handleMouseExited()
    }
}
