import AppKit

final class ApplicationCoordinator {
    private let settings = AppSettings()
    private let hotKeyManager: GlobalHotKeyManager
    private let commandPaletteFeature = DisplayCommandPaletteFeature()

    private let spaceLeaderFeature: SpaceLeaderFeature
    private let recipeStore = RecipeStore()
    private var appPaths: AppPaths?
    private var showcaseController: DisplayShowcaseWindowController?

    init() {
        hotKeyManager = GlobalHotKeyManager(
            modifiers: settings.hotKeyModifiers,
            keyCode: settings.hotKeyKeyCode
        )
        let spaceLauncherController = SpaceLauncherController(
            rootMap: WhichKeyMapFactory.makeDefaultMap(),
            ignoreFirstKeysWindow: settings.ignoreFirstKeysWindow
        )
        spaceLeaderFeature = SpaceLeaderFeature(
            settings: settings,
            spaceLauncherController: spaceLauncherController
        )
    }

    // Starts all app features and wiring once the app lifecycle has launched.
    func start() {
        setupAppPaths()
        setupRecipeStore()
        commandPaletteFeature.setup()
        // Show display showcase for testing
        showcaseController = DisplayShowcaseWindowController()
        showcaseController?.showWindow()
        spaceLeaderFeature.setup(
            onHoldActivated: { [weak self] in
                guard let self else { return }
                if self.commandPaletteFeature.isVisible {
                    self.commandPaletteFeature.close()
                }
            },
            onPaletteTriggerRequested: { [weak self] in
                self?.commandPaletteFeature.toggle()
            }
        )
        setupHotKey()
    }

    // Stops long-lived resources and global hooks before app termination.
    func stop() {
        hotKeyManager.unregister()
        spaceLeaderFeature.stop()
    }

    private func setupHotKey() {
        guard settings.hotKeyEnabled else {
            Log.info("Global hotkey disabled by config", module: "Input")
            return
        }

        hotKeyManager.onHotKeyPressed = { [weak self] in
            self?.commandPaletteFeature.toggle()
        }
        hotKeyManager.register()
    }

    private func setupAppPaths() {
        do {
            let paths = try AppPaths.resolve()
            try paths.ensureDirectoriesExist()
            appPaths = paths

            Log.info("XDG config: \(paths.configDir.path)", module: "AppPaths")
            Log.info("XDG data: \(paths.dataDir.path)", module: "AppPaths")
            Log.info("XDG cache: \(paths.cacheDir.path)", module: "AppPaths")
            Log.info("Recipes dir: \(paths.recipesDir.path)", module: "AppPaths")
        } catch {
            Log.error("Failed to initialize XDG paths: \(error.localizedDescription)", module: "AppPaths")
        }
    }

    private func setupRecipeStore() {
        guard let recipesDir = appPaths?.recipesDir else {
            Log.warn("Skipping recipe loading because app paths are not initialized.", module: "Recipes")
            return
        }

        let report = recipeStore.loadAll(from: recipesDir)
        commandPaletteFeature.setRecipes(recipeStore.allRecipes)
        Log.info("Loaded recipes: \(report.loadedCount)", module: "Recipes")

        if report.loadedCount == 0 {
            Log.warn("No recipes found in \(recipesDir.path). Add JSON files in this directory.", module: "Recipes")
        } else {
            let ids = recipeStore.allRecipes.map(\.id).joined(separator: ", ")
            Log.info("Recipe IDs: \(ids)", module: "Recipes")
        }

        if report.errorCount > 0 {
            Log.error("Recipe loading errors: \(report.errorCount)", module: "Recipes")
            for message in report.errors {
                Log.error(message, module: "Recipes")
            }
        }
    }
}
