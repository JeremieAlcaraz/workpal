import AppKit
import Carbon

final class SpaceLauncherController {
    private let session: WhichKeySession
    private let ignoreFirstKeysWindow: TimeInterval

    private var panel: NSPanel?
    private var view: WhichKeyOverlayView?
    private var isActive = false
    private var activatedAt: TimeInterval?

    init(rootMap: WhichKeyNode, ignoreFirstKeysWindow: TimeInterval) {
        self.session = WhichKeySession(root: rootMap)
        self.ignoreFirstKeysWindow = ignoreFirstKeysWindow
    }

    func setup() {
        let pair = makePanel()
        panel = pair.panel
        view = pair.view
        view?.onKeyPress = { [weak self] event in
            self?.handleInput(event)
        }
    }

    func activate() {
        guard !isActive else { return }
        isActive = true
        activatedAt = ProcessInfo.processInfo.systemUptime
        session.reset()
        refresh(status: "Type keys to navigate, Esc to close")

        NSApp.activate(ignoringOtherApps: true)
        panel?.center()
        panel?.makeKeyAndOrderFront(nil)
        if let view {
            panel?.makeFirstResponder(view)
        }
    }

    func deactivate() {
        guard isActive else { return }
        isActive = false
        activatedAt = nil
        session.reset()
        panel?.orderOut(nil)
        DispatchQueue.main.async {
            NSApp.hide(nil)
        }
    }

    var active: Bool { isActive }

    private func handleInput(_ event: NSEvent) {
        guard isActive else { return }

        if let activatedAt,
           ProcessInfo.processInfo.systemUptime - activatedAt < ignoreFirstKeysWindow {
            refresh(status: "Ignoring keys for \(String(format: "%.2f", ignoreFirstKeysWindow))s")
            return
        }

        if event.keyCode == UInt16(kVK_Escape) {
            deactivate()
            return
        }

        if event.keyCode == UInt16(kVK_Delete) {
            session.backspace()
            refresh(status: "Backspace")
            return
        }

        guard let key = normalizedKey(from: event) else { return }
        switch session.handleKey(key) {
        case .awaiting:
            refresh(status: "Waiting for next key")
        case .triggered:
            deactivate()
        case .invalid:
            NSSound.beep()
            refresh(status: "No mapping, sequence reset")
        }
    }

    private func refresh(status: String) {
        let node = session.currentNode()
        view?.update(sequence: session.sequence, options: Array(node.children), status: status)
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

    private func makePanel() -> (panel: NSPanel, view: WhichKeyOverlayView) {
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
