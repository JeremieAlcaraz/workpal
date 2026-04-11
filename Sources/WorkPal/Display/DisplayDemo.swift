import AppKit

/// Demo tool for testing the display system visually.
///
/// To run manually:
/// ```swift
/// let demo = DisplayDemo()
/// demo.run()
/// ```
///
/// Keyboard shortcuts:
/// - Cmd+1: Switch to List view
/// - Cmd+2: Switch to Gallery view
/// - Cmd+3: Switch to Table view
///
final class DisplayDemo {
    private var window: NSWindow!
    private var composer: DefaultDisplayComposer!
    private var viewSwitcher: ViewSwitcher!

    /// Runs the demo with a new window.
    /// Call this from a development test or main entry point.
    func run() {
        // Create composer
        composer = ComposerFactory.search(initialMode: .list)
        viewSwitcher = ViewSwitcher(composer: composer)

        // Setup callbacks
        composer.onItemSelected = { item in
            print("Selected: \(item.displayTitle)")
        }

        composer.onStateChanged = { state in
            print("State: \(state)")
        }

        // Create window
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )

        window.title = "Display System Demo (Cmd+1=List, Cmd+2=Gallery, Cmd+3=Table)"
        window.contentView = composer.rootView
        window.center()
        window.makeKeyAndOrderFront(nil)

        // Add key monitor
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return event }
            if self.viewSwitcher.handleKeyDown(event: event) {
                self.window.title = "Display System Demo - \(self.composer.currentViewMode.displayName) (Cmd+1=List, Cmd+2=Gallery, Cmd+3=Table)"
                return nil
            }
            return event
        }

        // Load sample data
        loadSampleData()

        // Setup nav panel
        if let layout = composer.layout as? SearchLayoutView {
            layout.setSources(["All", "Apps", "Commands", "Scripts"])
            layout.setFilters(["Enabled", "Safe Only"])
            layout.onSearchTextChanged = { query in
                print("Search: \(query)")
            }
        }

        // App delegate
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        NSApp.run()
    }

    /// Creates a sample composer without running the app.
    /// Use this to inspect the composer in tests.
    func createComposer() -> DefaultDisplayComposer {
        let composer = ComposerFactory.search(initialMode: .list)

        // Setup callbacks
        composer.onItemSelected = { item in
            print("Selected: \(item.displayTitle)")
        }

        // Load sample data
        let samples = [
            createRecipe(id: "1", title: "Open Browser", desc: "Opens default browser", tags: ["app"], risk: .safe),
            createRecipe(id: "2", title: "Send Slack Message", desc: "Sends a notification to Slack", tags: ["notify"], risk: .confirm),
            createRecipe(id: "3", title: "Delete All Data", desc: "⚠️ DELETES EVERYTHING", tags: ["danger"], risk: .danger),
            createRecipe(id: "4", title: "Git Status", desc: "Shows git repository status", tags: ["git", "dev"], risk: .safe),
            createRecipe(id: "5", title: "Deploy App", desc: "Deploys to production", tags: ["deploy"], risk: .danger),
        ]

        let items = samples.map { DisplayItem(recipe: $0) }
        composer.pushContent(items)

        return composer
    }

    private func loadSampleData() {
        // Sample recipes for demo
        let samples = [
            createRecipe(id: "1", title: "Open Browser", desc: "Opens default browser", tags: ["app"], risk: .safe),
            createRecipe(id: "2", title: "Send Slack Message", desc: "Sends a notification to Slack", tags: ["notify"], risk: .confirm),
            createRecipe(id: "3", title: "Delete All Data", desc: "⚠️ DELETES EVERYTHING", tags: ["danger"], risk: .danger),
            createRecipe(id: "4", title: "Git Status", desc: "Shows git repository status", tags: ["git", "dev"], risk: .safe),
            createRecipe(id: "5", title: "Deploy App", desc: "Deploys to production", tags: ["deploy"], risk: .danger),
            createRecipe(id: "6", title: "Open Terminal", desc: "Opens iTerm2", tags: ["app"], risk: .safe),
            createRecipe(id: "7", title: "Docker PS", desc: "List running containers", tags: ["docker"], risk: .safe),
            createRecipe(id: "8", title: "System Info", desc: "Shows system information", tags: ["system"], risk: .safe),
        ]

        let items = samples.map { DisplayItem(recipe: $0) }
        composer.pushContent(items)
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
}
