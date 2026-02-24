import AppKit
import Carbon

class AppDelegate: NSObject, NSApplicationDelegate {

    var panel: NSPanel!
    var hotKeyRef: EventHotKeyRef?
    var eventHandler: EventHandlerRef?

    func applicationDidFinishLaunching(_ notification: Notification) {
        createPanel()
        registerHotKey()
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
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let delegate = AppDelegate()
app.delegate = delegate

// Don't activate the app, just run in background
app.run()
