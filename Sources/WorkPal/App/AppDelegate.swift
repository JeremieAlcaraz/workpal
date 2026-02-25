import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings()
    private let hotKeyManager: GlobalHotKeyManager
    private let commandPaletteController = CommandPaletteController()
    private let spaceLauncherController: SpaceLauncherController
    private var appPaths: AppPaths?

    private lazy var spaceHoldController = SpaceHoldController(
        holdDuration: settings.holdSpaceDuration,
        disableAfterTypingWindow: settings.disableAfterTypingWindow
    )

    private var keyboardTap: GlobalKeyboardEventTap?

    override init() {
        hotKeyManager = GlobalHotKeyManager(
            modifiers: settings.hotKeyModifiers,
            keyCode: settings.hotKeyKeyCode
        )
        spaceLauncherController = SpaceLauncherController(
            rootMap: WhichKeyMapFactory.makeDefaultMap(),
            ignoreFirstKeysWindow: settings.ignoreFirstKeysWindow
        )
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupAppPaths()
        commandPaletteController.setup()
        spaceLauncherController.setup()
        setupHotKey()
        setupSpaceHoldMode()
    }

    func applicationWillTerminate(_ notification: Notification) {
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

            print("XDG config: \(paths.configDir.path)")
            print("XDG data: \(paths.dataDir.path)")
            print("XDG cache: \(paths.cacheDir.path)")
            print("Recipes dir: \(paths.recipesDir.path)")
        } catch {
            print("Failed to initialize XDG paths: \(error.localizedDescription)")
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
            print("Keyboard event tap enabled for Space hold mode")
        } else {
            print("Failed to create keyboard event tap. Enable Input Monitoring/Accessibility for WorkPal.")
        }
    }
}
