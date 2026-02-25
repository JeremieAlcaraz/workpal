import AppKit
import Carbon

final class WhichKeyNode {
    let title: String
    let action: (() -> Void)?
    var children: [String: WhichKeyNode]

    init(title: String, action: (() -> Void)? = nil, children: [String: WhichKeyNode] = [:]) {
        self.title = title
        self.action = action
        self.children = children
    }
}

final class WhichKeyOverlayView: NSView {
    var onKeyPress: ((NSEvent) -> Void)?

    private let titleLabel = NSTextField(labelWithString: "Hold Space Mode")
    private let sequenceLabel = NSTextField(labelWithString: "Sequence: <none>")
    private let statusLabel = NSTextField(labelWithString: "Type keys to navigate, Esc to close")
    private let hintsLabel = NSTextField(labelWithString: "")

    override var acceptsFirstResponder: Bool { true }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor(calibratedWhite: 0.10, alpha: 0.95).cgColor
        layer?.cornerRadius = 16

        titleLabel.font = NSFont.systemFont(ofSize: 24, weight: .semibold)
        titleLabel.textColor = NSColor.white
        titleLabel.frame = NSRect(x: 24, y: 196, width: 700, height: 32)

        sequenceLabel.font = NSFont.monospacedSystemFont(ofSize: 15, weight: .medium)
        sequenceLabel.textColor = NSColor(calibratedWhite: 0.92, alpha: 1.0)
        sequenceLabel.frame = NSRect(x: 24, y: 166, width: 700, height: 24)

        statusLabel.font = NSFont.systemFont(ofSize: 13, weight: .regular)
        statusLabel.textColor = NSColor(calibratedWhite: 0.75, alpha: 1.0)
        statusLabel.frame = NSRect(x: 24, y: 146, width: 700, height: 20)

        hintsLabel.font = NSFont.monospacedSystemFont(ofSize: 15, weight: .regular)
        hintsLabel.textColor = NSColor(calibratedWhite: 0.95, alpha: 1.0)
        hintsLabel.frame = NSRect(x: 24, y: 20, width: 700, height: 120)
        hintsLabel.lineBreakMode = .byWordWrapping
        hintsLabel.usesSingleLineMode = false

        addSubview(titleLabel)
        addSubview(sequenceLabel)
        addSubview(statusLabel)
        addSubview(hintsLabel)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func keyDown(with event: NSEvent) {
        onKeyPress?(event)
    }

    func update(sequence: [String], options: [(String, WhichKeyNode)], status: String) {
        let seqText = sequence.isEmpty ? "<none>" : sequence.joined(separator: " ")
        sequenceLabel.stringValue = "Sequence: \(seqText)"
        statusLabel.stringValue = status

        if options.isEmpty {
            hintsLabel.stringValue = "No further keys"
            return
        }

        let lines = options
            .sorted { $0.0 < $1.0 }
            .map { key, node in "[\(key)]  \(node.title)" }
            .joined(separator: "\n")
        hintsLabel.stringValue = lines
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {

    var panel: NSPanel!
    var whichKeyPanel: NSPanel!
    var whichKeyView: WhichKeyOverlayView!
    var hotKeyRef: EventHotKeyRef?
    var eventHandler: EventHandlerRef?
    var eventTap: CFMachPort?
    var eventTapRunLoopSource: CFRunLoopSource?
    var spaceHoldTimer: Timer?
    var isSpaceDown = false
    var didActivateFromCurrentSpaceHold = false
    var isPostingSyntheticSpace = false
    var spacePressToken: UInt64 = 0
    let syntheticEventMarker: Int64 = 0x57504C53 // "WPLS"
    var isWhichKeyModeActive = false
    var keySequence: [String] = []
    let holdDuration: TimeInterval = 0.5
    let predefinedKeyIgnoreWindow: TimeInterval = 0.20
    let disableAfterTypingWindow: TimeInterval = 0.0
    var whichKeyActivatedAt: TimeInterval?
    var lastTypingAt: TimeInterval = 0
    lazy var whichKeyRoot = buildWhichKeyTree()

    func applicationDidFinishLaunching(_ notification: Notification) {
        createPanel()
        createWhichKeyPanel()
        registerHotKey()
        registerKeyboardEventTap()
    }

    func createPanel() {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 80),
            styleMask: [
                .nonactivatingPanel,
                .titled,
                .fullSizeContentView
            ],
            backing: .buffered,
            defer: false
        )

        panel.center()
        panel.level = .floating
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = NSColor.windowBackgroundColor
        panel.isOpaque = false
        panel.hasShadow = true

        let textField = NSTextField(frame: NSRect(x: 20, y: 25, width: 560, height: 30))
        textField.placeholderString = "Type a command..."
        textField.isBezeled = false
        textField.focusRingType = .none
        textField.font = NSFont.systemFont(ofSize: 20)

        panel.contentView?.addSubview(textField)
        panel.makeFirstResponder(textField)
    }

    func createWhichKeyPanel() {
        whichKeyPanel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 760, height: 240),
            styleMask: [
                .nonactivatingPanel,
                .titled,
                .fullSizeContentView
            ],
            backing: .buffered,
            defer: false
        )

        whichKeyPanel.center()
        whichKeyPanel.level = .floating
        whichKeyPanel.titleVisibility = .hidden
        whichKeyPanel.titlebarAppearsTransparent = true
        whichKeyPanel.isMovableByWindowBackground = true
        whichKeyPanel.backgroundColor = .clear
        whichKeyPanel.isOpaque = false
        whichKeyPanel.hasShadow = true

        whichKeyView = WhichKeyOverlayView(frame: NSRect(x: 0, y: 0, width: 760, height: 240))
        whichKeyView.onKeyPress = { [weak self] event in
            self?.handleWhichKeyInput(event: event)
        }
        whichKeyPanel.contentView = whichKeyView
    }

    func registerKeyboardEventTap() {
        let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(event) }
            let appDelegate = Unmanaged<AppDelegate>.fromOpaque(userInfo).takeUnretainedValue()
            return appDelegate.handleTappedEvent(type: type, event: event)
        }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            print("Failed to create keyboard event tap. Enable Input Monitoring/Accessibility for WorkPal.")
            return
        }

        eventTap = tap
        eventTapRunLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        if let source = eventTapRunLoopSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            print("Keyboard event tap enabled for Space hold mode")
        }
    }

    func handleTappedEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        guard type == .keyDown || type == .keyUp else {
            return Unmanaged.passUnretained(event)
        }

        if event.getIntegerValueField(.eventSourceUserData) == syntheticEventMarker {
            return Unmanaged.passUnretained(event)
        }

        if isPostingSyntheticSpace {
            return Unmanaged.passUnretained(event)
        }

        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        let isSpace = keyCode == Int64(kVK_Space)
        let flags = event.flags
        let hasModifiers = flags.intersection([.maskCommand, .maskAlternate, .maskControl, .maskShift, .maskSecondaryFn]).isEmpty == false
        let now = ProcessInfo.processInfo.systemUptime

        if !isSpace && type == .keyDown {
            lastTypingAt = now
        }

        guard isSpace, !hasModifiers else {
            return Unmanaged.passUnretained(event)
        }

        if type == .keyDown {
            if disableAfterTypingWindow > 0, now - lastTypingAt < disableAfterTypingWindow {
                return Unmanaged.passUnretained(event)
            }
            if !isSpaceDown {
                isSpaceDown = true
                didActivateFromCurrentSpaceHold = false
                spacePressToken &+= 1
                let token = spacePressToken
                DispatchQueue.main.async { [weak self] in
                    self?.spaceHoldTimer?.invalidate()
                    self?.spaceHoldTimer = Timer.scheduledTimer(withTimeInterval: self?.holdDuration ?? 0.5, repeats: false) { [weak self] _ in
                        guard let self = self else { return }
                        guard self.spacePressToken == token, self.isSpaceDown else { return }
                        self.didActivateFromCurrentSpaceHold = true
                        self.activateWhichKeyMode()
                    }
                }
            }
            return nil
        }

        if type == .keyUp {
            isSpaceDown = false
            spacePressToken &+= 1
            DispatchQueue.main.async { [weak self] in
                self?.spaceHoldTimer?.invalidate()
            }
            if didActivateFromCurrentSpaceHold {
                didActivateFromCurrentSpaceHold = false
                if isWhichKeyModeActive {
                    deactivateWhichKeyMode()
                }
            } else {
                postSyntheticSpace()
            }
            return nil
        }

        return Unmanaged.passUnretained(event)
    }

    func postSyntheticSpace() {
        guard let source = CGEventSource(stateID: .combinedSessionState) else { return }
        isPostingSyntheticSpace = true
        let down = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_Space), keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_Space), keyDown: false)
        down?.setIntegerValueField(.eventSourceUserData, value: syntheticEventMarker)
        up?.setIntegerValueField(.eventSourceUserData, value: syntheticEventMarker)
        down?.post(tap: .cgAnnotatedSessionEventTap)
        up?.post(tap: .cgAnnotatedSessionEventTap)
        isPostingSyntheticSpace = false
    }

    func registerHotKey() {
        // Register for hot key events
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let handlerBlock: EventHandlerUPP = { _, event, userData -> OSStatus in
            guard let userData = userData else { return OSStatus(eventNotHandledErr) }
            let appDelegate = Unmanaged<AppDelegate>.fromOpaque(userData).takeUnretainedValue()
            appDelegate.togglePanel()
            return noErr
        }

        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            handlerBlock,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandler
        )

        if status != noErr {
            print("Failed to install event handler: \(status)")
            return
        }

        // Register Cmd+Alt+Space hotkey
        let hotKeyID = EventHotKeyID(
            signature: OSType(0x57504C4D), // "WPLM" = WorkPal LauncMe
            id: 1
        )

        let registerStatus = RegisterEventHotKey(
            UInt32(kVK_Space),
            UInt32(cmdKey | optionKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )

        if registerStatus != noErr {
            print("Failed to register hotkey: \(registerStatus)")
        } else {
            print("Hotkey registered: Cmd+Alt+Space")
        }
    }

    func activateWhichKeyMode() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if self.panel.isVisible {
                self.panel.orderOut(nil)
            }
            self.isWhichKeyModeActive = true
            self.keySequence.removeAll()
            self.whichKeyActivatedAt = ProcessInfo.processInfo.systemUptime
            self.refreshWhichKeyUI(status: "Type keys to navigate, Esc to close")
            NSApp.activate(ignoringOtherApps: true)
            self.whichKeyPanel.center()
            self.whichKeyPanel.makeKeyAndOrderFront(nil)
            self.whichKeyPanel.makeFirstResponder(self.whichKeyView)
        }
    }

    func deactivateWhichKeyMode() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.isWhichKeyModeActive = false
            self.keySequence.removeAll()
            self.whichKeyActivatedAt = nil
            self.whichKeyPanel.orderOut(nil)
        }
    }

    func handleWhichKeyInput(event: NSEvent) {
        guard isWhichKeyModeActive else { return }
        if let activatedAt = whichKeyActivatedAt,
           ProcessInfo.processInfo.systemUptime - activatedAt < predefinedKeyIgnoreWindow {
            refreshWhichKeyUI(status: "Ignoring keys for \(String(format: "%.2f", predefinedKeyIgnoreWindow))s")
            return
        }

        if event.keyCode == UInt16(kVK_Escape) {
            deactivateWhichKeyMode()
            return
        }

        if event.keyCode == UInt16(kVK_Delete) {
            if !keySequence.isEmpty {
                keySequence.removeLast()
            }
            refreshWhichKeyUI(status: "Backspace")
            return
        }

        guard let key = normalizedKey(from: event) else { return }
        keySequence.append(key)

        if let node = nodeForSequence(keySequence) {
            if let action = node.action {
                action()
                deactivateWhichKeyMode()
                return
            }
            refreshWhichKeyUI(status: "Waiting for next key")
        } else {
            keySequence.removeAll()
            NSSound.beep()
            refreshWhichKeyUI(status: "No mapping, sequence reset")
        }
    }

    func refreshWhichKeyUI(status: String) {
        let node = nodeForSequence(keySequence) ?? whichKeyRoot
        let options = Array(node.children)
        whichKeyView.update(sequence: keySequence, options: options, status: status)
    }

    func normalizedKey(from event: NSEvent) -> String? {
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

    func nodeForSequence(_ sequence: [String]) -> WhichKeyNode? {
        var current = whichKeyRoot
        for key in sequence {
            guard let next = current.children[key] else { return nil }
            current = next
        }
        return current
    }

    func buildWhichKeyTree() -> WhichKeyNode {
        let root = WhichKeyNode(title: "Root")
        root.children = [
            "g": WhichKeyNode(
                title: "Go",
                children: [
                    "p": WhichKeyNode(title: "Open Palette", action: {
                        print("Action: Open Palette")
                    }),
                    "t": WhichKeyNode(title: "Toggle Theme", action: {
                        print("Action: Toggle Theme")
                    })
                ]
            ),
            "o": WhichKeyNode(
                title: "Open",
                children: [
                    "r": WhichKeyNode(title: "Recent Items", action: {
                        print("Action: Open Recent Items")
                    }),
                    "n": WhichKeyNode(title: "Notes", action: {
                        print("Action: Open Notes")
                    })
                ]
            ),
            "s": WhichKeyNode(
                title: "Search",
                children: [
                    "w": WhichKeyNode(title: "Search Web", action: {
                        print("Action: Search Web")
                    }),
                    "f": WhichKeyNode(title: "Search Files", action: {
                        print("Action: Search Files")
                    })
                ]
            )
        ]
        return root
    }

    func togglePanel() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if self.panel.isVisible {
                self.panel.orderOut(nil)
            } else {
                self.panel.center()
                self.panel.makeKeyAndOrderFront(nil)
                self.panel.makeFirstResponder(self.panel.contentView?.subviews.first)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let hotKeyRef = hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        if let eventHandler = eventHandler {
            RemoveEventHandler(eventHandler)
        }
        if let source = eventTapRunLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        if let tap = eventTap {
            CFMachPortInvalidate(tap)
        }
        eventTapRunLoopSource = nil
        eventTap = nil
        spaceHoldTimer?.invalidate()
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let delegate = AppDelegate()
app.delegate = delegate

// Don't activate the app, just run in background
app.run()
