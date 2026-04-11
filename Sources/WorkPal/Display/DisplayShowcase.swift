import AppKit

/// A showcase window for testing all display views.
///
/// Shows all 3 view modes (LIST, GALLERY, TABLE) with buttons to switch between them.
final class DisplayShowcaseWindowController: NSWindowController {
    private var composer: DefaultDisplayComposer!
    private var adapter: RecipeSearchDisplayAdapter!

    convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1000, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Display System Showcase - Test All Views"
        window.center()
        self.init(window: window)
        setup()
    }

    private func setup() {
        // Create display system
        composer = ComposerFactory.search(initialMode: .list)
        adapter = RecipeSearchDisplayAdapter()

        // Wire selection
        composer.onItemSelected = { item in
            print("[Showcase] Selected: \(item.displayTitle)")
        }

        // Create content view
        let contentView = NSView(frame: NSRect(x: 0, y: 0, width: 1000, height: 700))
        contentView.wantsLayer = true

        // Toolbar at top
        let toolbar = createToolbar()
        contentView.addSubview(toolbar)

        // Add composer root view
        let displayContainer = composer.rootView
        displayContainer.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(displayContainer)

        // Layout
        toolbar.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            toolbar.topAnchor.constraint(equalTo: contentView.topAnchor),
            toolbar.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            toolbar.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            toolbar.heightAnchor.constraint(equalToConstant: 60),

            displayContainer.topAnchor.constraint(equalTo: toolbar.bottomAnchor),
            displayContainer.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            displayContainer.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            displayContainer.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
        ])

        window?.contentView = contentView

        // Load sample data
        loadSampleData()
    }

    private func createToolbar() -> NSView {
        let toolbar = NSView()
        toolbar.wantsLayer = true
        toolbar.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor

        let stackView = NSStackView()
        stackView.orientation = .horizontal
        stackView.spacing = 12
        stackView.translatesAutoresizingMaskIntoConstraints = false
        toolbar.addSubview(stackView)

        // Title
        let titleLabel = NSTextField(labelWithString: "Display Views:")
        titleLabel.font = .boldSystemFont(ofSize: 14)
        stackView.addArrangedSubview(titleLabel)

        // View buttons
        let listButton = NSButton(title: "LIST (1)", target: self, action: #selector(switchToList))
        let galleryButton = NSButton(title: "GALLERY (2)", target: self, action: #selector(switchToGallery))
        let tableButton = NSButton(title: "TABLE (3)", target: self, action: #selector(switchToTable))

        stackView.addArrangedSubview(listButton)
        stackView.addArrangedSubview(galleryButton)
        stackView.addArrangedSubview(tableButton)

        NSLayoutConstraint.activate([
            stackView.centerXAnchor.constraint(equalTo: toolbar.centerXAnchor),
            stackView.centerYAnchor.constraint(equalTo: toolbar.centerYAnchor)
        ])

        return toolbar
    }

    @objc private func switchToList() {
        composer.switchView(to: .list)
        print("[Showcase] Switched to LIST")
    }

    @objc private func switchToGallery() {
        composer.switchView(to: .gallery)
        print("[Showcase] Switched to GALLERY")
    }

    @objc private func switchToTable() {
        composer.switchView(to: .table)
        print("[Showcase] Switched to TABLE")
    }

    private func loadSampleData() {
        let samples = [
            createRecipe(id: "1", title: "Open Browser", desc: "Opens default browser", tags: ["app"], risk: .safe),
            createRecipe(id: "2", title: "Send Slack", desc: "Sends notification", tags: ["notify"], risk: .confirm),
            createRecipe(id: "3", title: "Delete Data", desc: "Deletes data", tags: ["danger"], risk: .danger),
            createRecipe(id: "4", title: "Git Status", desc: "Shows git status", tags: ["git", "dev"], risk: .safe),
            createRecipe(id: "5", title: "Deploy App", desc: "Deploys to prod", tags: ["deploy"], risk: .danger),
            createRecipe(id: "6", title: "Open Terminal", desc: "Opens iTerm2", tags: ["app"], risk: .safe),
            createRecipe(id: "7", title: "Docker PS", desc: "List containers", tags: ["docker"], risk: .safe),
            createRecipe(id: "8", title: "System Info", desc: "System info", tags: ["system"], risk: .safe),
        ]

        adapter.loadRecipes(samples)
        composer.pushContent(adapter.displayItems)

        // Setup search
        if let layout = composer.layout as? SearchLayoutView {
            layout.setSources(["All", "App", "Dev", "System"])
            layout.setFilters(["Safe Only"])
            layout.onSearchTextChanged = { [weak self] query in
                _ = self?.adapter.search(query: query)
                if let items = self?.adapter.displayItems {
                    self?.composer.pushContent(items)
                }
            }
        }
    }

    private func createRecipe(id: String, title: String, desc: String, tags: [String], risk: RecipeRisk) -> Recipe {
        Recipe(
            id: "demo.\(id)",
            title: title,
            description: desc,
            keywords: tags,
            tags: tags,
            enabled: true,
            risk: risk,
            inputs: [],
            steps: [
                RecipeStep(
                    run: "local.notify",
                    cmd: nil,
                    cwd: nil,
                    timeoutMs: nil,
                    method: nil,
                    url: nil,
                    headers: nil,
                    json: nil,
                    target: nil,
                    title: title,
                    body: desc
                )
            ]
        )
    }

    func showWindow() {
        window?.makeKeyAndOrderFront(nil)
        window?.center()
    }
}
