import AppKit

final class SpaceLeaderFeature {
    private let settings: AppSettings
    private let spaceLauncherController: SpaceLauncherController

    private lazy var spaceHoldController = SpaceHoldController(
        holdDuration: settings.holdSpaceDuration,
        disableAfterTypingWindow: settings.disableAfterTypingWindow,
        excludedAppMatchers: settings.spaceHoldExcludedAppMatchers,
        enableDebugLogs: settings.enableSpaceHoldDebugLogs
    )

    private var keyboardTap: GlobalKeyboardEventTap?
    private var onHoldActivated: (() -> Void)?

    init(
        settings: AppSettings,
        spaceLauncherController: SpaceLauncherController
    ) {
        self.settings = settings
        self.spaceLauncherController = spaceLauncherController
    }

    func setup(onHoldActivated: @escaping () -> Void) {
        self.onHoldActivated = onHoldActivated

        spaceLauncherController.setup()
        setupSpaceHoldMode()
    }

    func stop() {
        keyboardTap?.stop()
        spaceHoldController.invalidateTimer()
    }

    private func setupSpaceHoldMode() {
        spaceHoldController.onHoldActivated = { [weak self] in
            self?.onHoldActivated?()
            self?.spaceLauncherController.activate()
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
}
