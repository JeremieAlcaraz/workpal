import AppKit
import Carbon

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings()
    private let hotKeyManager: GlobalHotKeyManager
    private let rootMap = WhichKeyMapFactory.makeDefaultMap()

    private lazy var whichKeySession = WhichKeySession(root: rootMap)
    private lazy var spaceHoldController = SpaceHoldController(
        holdDuration: settings.holdSpaceDuration,
        disableAfterTypingWindow: settings.disableAfterTypingWindow
    )

    private var keyboardTap: GlobalKeyboardEventTap?
    private var launcherPanel: NSPanel?
    private var launcherInput: NSTextField?
    private var whichKeyPanel: NSPanel?
    private var whichKeyView: WhichKeyOverlayView?
    private var isWhichKeyModeActive = false
    private var whichKeyActivatedAt: TimeInterval?

    override init() {
        hotKeyManager = GlobalHotKeyManager(
            modifiers: settings.hotKeyModifiers,
            keyCode: settings.hotKeyKeyCode
        )
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupPanels()
        setupHotKey()
        setupSpaceHoldMode()
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeyManager.unregister()
        keyboardTap?.stop()
        spaceHoldController.invalidateTimer()
    }

    private func setupPanels() {
        launcherPanel = makeLauncherPanel()
        let whichKey = makeWhichKeyPanel()
        whichKeyPanel = whichKey.panel
        whichKeyView = whichKey.view
        whichKeyView?.onKeyPress = { [weak self] event in
            self?.handleWhichKeyInput(event)
        }
    }

    private func setupHotKey() {
        hotKeyManager.onHotKeyPressed = { [weak self] in
            self?.toggleLauncherPanel()
        }
        hotKeyManager.register()
    }

    private func setupSpaceHoldMode() {
        spaceHoldController.onHoldActivated = { [weak self] in
            self?.activateWhichKeyMode()
        }
        spaceHoldController.onHoldReleased = { [weak self] in
            if self?.isWhichKeyModeActive == true {
                self?.deactivateWhichKeyMode()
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

    private func activateWhichKeyMode() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if self.launcherPanel?.isVisible == true {
                self.launcherPanel?.orderOut(nil)
            }

            self.isWhichKeyModeActive = true
            self.whichKeyActivatedAt = ProcessInfo.processInfo.systemUptime
            self.whichKeySession.reset()
            self.refreshWhichKeyUI(status: "Type keys to navigate, Esc to close")

            NSApp.activate(ignoringOtherApps: true)
            self.whichKeyPanel?.center()
            self.whichKeyPanel?.makeKeyAndOrderFront(nil)
            if let view = self.whichKeyView {
                self.whichKeyPanel?.makeFirstResponder(view)
            }
        }
    }

    private func deactivateWhichKeyMode() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isWhichKeyModeActive = false
            self.whichKeyActivatedAt = nil
            self.whichKeySession.reset()
            self.whichKeyPanel?.orderOut(nil)
        }
    }

    private func handleWhichKeyInput(_ event: NSEvent) {
        guard isWhichKeyModeActive else { return }

        if let activatedAt = whichKeyActivatedAt,
           ProcessInfo.processInfo.systemUptime - activatedAt < settings.ignoreFirstKeysWindow {
            refreshWhichKeyUI(status: "Ignoring keys for \(String(format: "%.2f", settings.ignoreFirstKeysWindow))s")
            return
        }

        if event.keyCode == UInt16(kVK_Escape) {
            deactivateWhichKeyMode()
            return
        }

        if event.keyCode == UInt16(kVK_Delete) {
            whichKeySession.backspace()
            refreshWhichKeyUI(status: "Backspace")
            return
        }

        guard let key = normalizedKey(from: event) else { return }
        let outcome = whichKeySession.handleKey(key)

        switch outcome {
        case .awaiting:
            refreshWhichKeyUI(status: "Waiting for next key")
        case .triggered:
            deactivateWhichKeyMode()
        case .invalid:
            NSSound.beep()
            refreshWhichKeyUI(status: "No mapping, sequence reset")
        }
    }

    private func refreshWhichKeyUI(status: String) {
        let node = whichKeySession.currentNode()
        whichKeyView?.update(
            sequence: whichKeySession.sequence,
            options: Array(node.children),
            status: status
        )
    }

    private func normalizedKey(from event: NSEvent) -> String? {
        guard let chars = event.charactersIgnoringModifiers?.lowercased(), !chars.isEmpty else {
            return nil
        }

        let first = String(chars.prefix(1))
        let allowed = CharacterSet.alphanumerics
        guard first.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            return nil
        }

        return first
    }

    private func toggleLauncherPanel() {
        DispatchQueue.main.async { [weak self] in
            guard let self, let panel = self.launcherPanel else { return }
            if panel.isVisible {
                self.closeLauncherPanel()
            } else {
                NSApp.activate(ignoringOtherApps: true)
                panel.center()
                panel.orderFrontRegardless()
                panel.makeKeyAndOrderFront(nil)
                if let input = self.launcherInput {
                    panel.makeFirstResponder(input)
                }
            }
        }
    }

    private func makeLauncherPanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 80),
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        panel.center()
        panel.level = .floating
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = CatppuccinFrappeTheme.mantle
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = true

        let input = LauncherInputField(frame: NSRect(x: 20, y: 25, width: 560, height: 30))
        input.placeholderString = "Type a command..."
        input.isBezeled = false
        input.focusRingType = .none
        input.textColor = CatppuccinFrappeTheme.text
        input.backgroundColor = .clear
        input.font = NSFont.systemFont(ofSize: 20)
        input.onEscape = { [weak self] in
            self?.closeLauncherPanel()
        }

        panel.contentView?.addSubview(input)
        panel.makeFirstResponder(input)
        if let contentView = panel.contentView {
            contentView.wantsLayer = true
            GlowEffects.applyAnimatedTriColorGlow(to: contentView, cornerRadius: 12)
        }

        launcherInput = input
        return panel
    }

    private func closeLauncherPanel() {
        launcherPanel?.orderOut(nil)
    }

    private func makeWhichKeyPanel() -> (panel: NSPanel, view: WhichKeyOverlayView) {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 760, height: 240),
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        panel.center()
        panel.level = .floating
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true

        let view = WhichKeyOverlayView(frame: NSRect(x: 0, y: 0, width: 760, height: 240))
        panel.contentView = view
        return (panel, view)
    }
}
