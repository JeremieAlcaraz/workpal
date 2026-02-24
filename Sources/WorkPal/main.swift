import AppKit

class AppDelegate: NSObject, NSApplicationDelegate {

    var panel: NSPanel!

    func applicationDidFinishLaunching(_ notification: Notification) {
        createPanel()
        panel.makeKeyAndOrderFront(nil)
    }

    func createPanel() {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 80),
            styleMask: [
                .nonactivatingPanel,
                .titled
            ],
            backing: .buffered,
            defer: false
        )

        panel.center()
        panel.level = .floating
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true

        let textField = NSTextField(frame: NSRect(x: 20, y: 25, width: 560, height: 30))
        textField.placeholderString = "Type a command..."
        textField.isBezeled = false
        textField.focusRingType = .none
        textField.font = NSFont.systemFont(ofSize: 20)

        panel.contentView?.addSubview(textField)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let delegate = AppDelegate()
app.delegate = delegate

app.activate(ignoringOtherApps: true)
app.run()
