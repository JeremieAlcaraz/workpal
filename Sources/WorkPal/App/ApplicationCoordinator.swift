import AppKit

final class ApplicationCoordinator {
    private let settings = AppSettings()
    private let hotKeyManager: GlobalHotKeyManager
    private let commandPaletteController = CommandPaletteController()
    private let spaceLauncherController: SpaceLauncherController
    private let recipeStore = RecipeStore()
    private var appPaths: AppPaths?

    private lazy var spaceHoldController = SpaceHoldController(
        holdDuration: settings.holdSpaceDuration,
        disableAfterTypingWindow: settings.disableAfterTypingWindow,
        excludedAppMatchers: settings.spaceHoldExcludedAppMatchers,
        enableDebugLogs: settings.enableSpaceHoldDebugLogs
    )

    private var keyboardTap: GlobalKeyboardEventTap?

    init() {
        hotKeyManager = GlobalHotKeyManager(
            modifiers: settings.hotKeyModifiers,
            keyCode: settings.hotKeyKeyCode
        )
        spaceLauncherController = SpaceLauncherController(
            rootMap: WhichKeyMapFactory.makeDefaultMap(),
            ignoreFirstKeysWindow: settings.ignoreFirstKeysWindow
        )
    }

    // Starts all app features and wiring once the app lifecycle has launched.
    func start() {
        setupAppPaths()
        setupRecipeStore()
        commandPaletteController.setup()
        spaceLauncherController.setup()
        setupHotKey()
        setupSpaceHoldMode()
    }

    // Stops long-lived resources and global hooks before app termination.
    func stop() {
        hotKeyManager.unregister()
        keyboardTap?.stop()
        spaceHoldController.invalidateTimer()
    }

    private func setupHotKey() {
        hotKeyManager.onHotKeyPressed = { [weak self] in
            self?.commandPaletteController.toggle()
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

    private func setupSpaceHoldMode() {
        spaceHoldController.onHoldActivated = { [weak self] in
            guard let self else { return }
            if self.commandPaletteController.isVisible {
                self.commandPaletteController.close()
            }
            self.spaceLauncherController.activate()
        }

        spaceHoldController.onHoldReleased = { [weak self] in
            if self?.spaceLauncherController.active == true {
                self?.spaceLauncherController.deactivate()
            }
        }

        keyboardTap = GlobalKeyboardEventTap { [weak self] type, event in
            guard let self else { return Unmanaged.passUnretained(event) }
            return self.spaceHoldController.handleEvent(type: type, event: event)
        }

        if keyboardTap?.start() == true {
            Log.info("Keyboard event tap enabled for Space hold mode", module: "Input")
            let excluded = settings.spaceHoldExcludedAppMatchers.sorted().joined(separator: ", ")
            Log.info("Space hold bypass for apps: \(excluded)", module: "Input")
        } else {
            Log.error("Failed to create keyboard event tap. Enable Input Monitoring/Accessibility for WorkPal.", module: "Input")
        }
    }

    private func setupRecipeStore() {
        guard let recipesDir = appPaths?.recipesDir else {
            Log.warn("Skipping recipe loading because app paths are not initialized.", module: "Recipes")
            return
        }

        let report = recipeStore.loadAll(from: recipesDir)
        commandPaletteController.setRecipes(recipeStore.allRecipes)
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
