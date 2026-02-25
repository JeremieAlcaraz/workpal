import AppKit
import Carbon

final class LauncherInputField: NSTextField {
    var onEscape: (() -> Void)?
    var onArrowDown: (() -> Void)?
    var onArrowUp: (() -> Void)?
    var onEnter: (() -> Void)?

    override func doCommand(by selector: Selector) {
        if selector == #selector(NSResponder.cancelOperation(_:)) {
            onEscape?()
            return
        }
        if selector == #selector(NSResponder.moveDown(_:))
            || selector == #selector(NSResponder.moveToEndOfDocument(_:))
            || selector == #selector(NSResponder.moveToEndOfParagraph(_:)) {
            onArrowDown?()
            return
        }
        if selector == #selector(NSResponder.moveUp(_:))
            || selector == #selector(NSResponder.moveToBeginningOfDocument(_:))
            || selector == #selector(NSResponder.moveToBeginningOfParagraph(_:)) {
            onArrowUp?()
            return
        }
        if selector == #selector(NSResponder.insertNewline(_:)) {
            onEnter?()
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
        if event.keyCode == UInt16(kVK_UpArrow) {
            onArrowUp?()
            return
        }
        if event.keyCode == UInt16(kVK_Return) || event.keyCode == UInt16(kVK_ANSI_KeypadEnter) {
            onEnter?()
            return
        }
        super.keyDown(with: event)
    }
}
