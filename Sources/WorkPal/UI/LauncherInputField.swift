import AppKit
import Carbon

final class LauncherInputField: NSTextField {
    var onEscape: (() -> Void)?
    var onArrowDown: (() -> Void)?

    override func doCommand(by selector: Selector) {
        if selector == #selector(NSResponder.moveDown(_:)) {
            onArrowDown?()
            return
        }
        super.doCommand(by: selector)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == UInt16(kVK_Escape) {
            onEscape?()
            return
        }
        if event.keyCode == UInt16(kVK_DownArrow) {
            onArrowDown?()
            return
        }
        super.keyDown(with: event)
    }
}
