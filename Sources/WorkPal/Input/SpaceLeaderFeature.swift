import AppKit

final class SpaceLeaderFeature {
    private let settings: AppSettings
    private let spaceLauncherController: SpaceLauncherController

    private lazy var spaceHoldController = SpaceHoldController(
        holdDuration: settings.holdSpaceDuration,
        disableAfterTypingWindow: settings.disableAfterTypingWindow,
        enableDoubleRightShift: settings.paletteTriggerMode == .doubleRightShift,
        doubleTapWindow: settings.doubleTapWindow,
        excludedAppMatchers: settings.spaceHoldExcludedAppMatchers,
        enableDebugLogs: settings.enableSpaceHoldDebugLogs
    )

    // Diagnostic: verify init values at construction time
    private var didLogInit = false
    private func logInitOnce() {
        guard !didLogInit else { return }
        didLogInit = true
        Log.info("SpaceHoldController init: enableDoubleRightShift=\(settings.paletteTriggerMode == .doubleRightShift) doubleTapWindow=\(settings.doubleTapWindow)", module: "Input")
    }

    private var keyboardTap: GlobalKeyboardEventTap?
    private var onHoldActivated: (() -> Void)?
    private var onPaletteTriggerRequested: (() -> Void)?

    init(
        settings: AppSettings,
        spaceLauncherController: SpaceLauncherController
    ) {
        self.settings = settings
        self.spaceLauncherController = spaceLauncherController
    }

    func setup(onHoldActivated: @escaping () -> Void, onPaletteTriggerRequested: (() -> Void)? = nil) {
        self.onHoldActivated = onHoldActivated
        self.onPaletteTriggerRequested = onPaletteTriggerRequested

        logInitOnce()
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

        spaceHoldController.onDoubleRightShift = { [weak self] in
            self?.onPaletteTriggerRequested?()
        }

        keyboardTap = GlobalKeyboardEventTap { [weak self] type, event in
            guard let self else { return Unmanaged.passUnretained(event) }
            return self.spaceHoldController.handleEvent(type: type, event: event)
        }

        if keyboardTap?.start() == true {
            Log.info("Keyboard event tap enabled for Space hold mode", module: "Input")
            Log.info("Palette trigger mode: \(settings.paletteTriggerMode.rawValue), doubleTapWindow=\(Int(settings.doubleTapWindow * 1000))ms", module: "Input")
            let excluded = settings.spaceHoldExcludedAppMatchers.sorted().joined(separator: ", ")
            Log.info("Space hold bypass for apps: \(excluded)", module: "Input")
        } else {
            Log.error("Failed to create keyboard event tap. Enable Input Monitoring/Accessibility for WorkPal.", module: "Input")
        }
    }
}
