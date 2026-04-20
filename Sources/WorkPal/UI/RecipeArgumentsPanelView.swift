import AppKit
import Carbon

final class RecipeArgumentsPanelView: NSView {
    enum PresentationStyle {
        case docked
        case inline
    }

    var onSubmit: (([String: String]) -> Void)?
    var onCancel: (() -> Void)?
    var onBackTabFromFirstField: (() -> Void)?
    var onValuesChanged: (([String: String]) -> Void)?

    private let titleLabel: NSTextField = {
        let label = NSTextField(labelWithString: "Arguments")
        label.font = .systemFont(ofSize: 11, weight: .semibold)
        label.textColor = .secondaryLabelColor
        return label
    }()

    private let stackView: NSStackView = {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.spacing = 8
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()

    private(set) var currentRecipeID: String?
    private(set) var visibleInputCount = 0

    private var presentationStyle: PresentationStyle = .docked
    private var inputOrder: [String] = []
    private var inputByName: [String: RecipeInput] = [:]
    private var controls: [String: NSControl] = [:]
    private var controlsByIndex: [Int: NSControl] = [:]
    private var controlWidthConstraints: [String: NSLayoutConstraint] = [:]
    private var inputLabels: [String: NSTextField] = [:]
    private var errorLabels: [String: NSTextField] = [:]
    private var dateHasExplicitValue: [String: Bool] = [:]

    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false
        return formatter
    }()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.45).cgColor

        addSubview(stackView)
        stackView.addArrangedSubview(titleLabel)

        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            stackView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            stackView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            stackView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8)
        ])
    }

    func setPresentationStyle(_ style: PresentationStyle) {
        presentationStyle = style
        applyStyle()
    }

    func configure(for recipe: Recipe?) {
        clearRows()
        currentRecipeID = recipe?.id

        guard let recipe else {
            visibleInputCount = 0
            isHidden = true
            return
        }

        let inputs = Array(recipe.inputs.prefix(3))
        visibleInputCount = inputs.count
        isHidden = inputs.isEmpty

        for input in inputs {
            addRow(for: input)
        }
    }

    func collectedValues() -> [String: String] {
        var values: [String: String] = [:]

        for name in inputOrder {
            guard let input = inputByName[name], let control = controls[name] else {
                values[name] = ""
                continue
            }

            switch input.type {
            case .choice:
                if let popup = control as? NSPopUpButton {
                    values[name] = popup.titleOfSelectedItem ?? ""
                } else {
                    values[name] = control.stringValue
                }

            case .date:
                if dateHasExplicitValue[name] != true {
                    values[name] = ""
                } else if let picker = control as? NSDatePicker {
                    values[name] = dateFormatter.string(from: picker.dateValue)
                } else {
                    values[name] = control.stringValue
                }

            default:
                values[name] = control.stringValue
            }
        }

        return values
    }

    func focusFirstField() {
        guard let first = inputOrder.first, let control = controls[first] else { return }
        window?.makeFirstResponder(control)
    }

    func setError(for inputName: String, message: String?) {
        guard let label = errorLabels[inputName] else { return }
        label.stringValue = message ?? ""
        let shouldHide = (message == nil || message?.isEmpty == true) || presentationStyle == .inline
        label.isHidden = shouldHide
    }

    private func applyStyle() {
        let isInline = presentationStyle == .inline
        titleLabel.isHidden = isInline
        layer?.cornerRadius = isInline ? 0 : 8
        layer?.backgroundColor = isInline
            ? NSColor.clear.cgColor
            : NSColor.windowBackgroundColor.withAlphaComponent(0.45).cgColor

        for name in inputOrder {
            inputLabels[name]?.isHidden = isInline
            errorLabels[name]?.isHidden = isInline || (errorLabels[name]?.stringValue.isEmpty ?? true)
            controlWidthConstraints[name]?.constant = isInline ? 110 : 260
        }
    }

    private func clearRows() {
        for view in stackView.arrangedSubviews where view !== titleLabel {
            stackView.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        inputOrder.removeAll()
        inputByName.removeAll()
        controls.removeAll()
        controlsByIndex.removeAll()
        controlWidthConstraints.removeAll()
        inputLabels.removeAll()
        errorLabels.removeAll()
        dateHasExplicitValue.removeAll()
    }

    private func addRow(for input: RecipeInput) {
        inputOrder.append(input.name)
        inputByName[input.name] = input
        let index = inputOrder.count - 1

        let row = NSStackView()
        row.orientation = .vertical
        row.spacing = 4
        row.alignment = .leading

        let label = NSTextField(labelWithString: input.name)
        label.font = .systemFont(ofSize: 11, weight: .medium)
        label.textColor = .labelColor

        let control: NSControl
        switch input.type {
        case .choice:
            control = makeChoiceControl(for: input, index: index)
        case .date:
            control = makeDateControl(for: input, index: index)
        default:
            control = makeTextControl(for: input, index: index)
        }

        let errorLabel = NSTextField(labelWithString: "")
        errorLabel.font = .systemFont(ofSize: 10)
        errorLabel.textColor = .systemRed
        errorLabel.isHidden = true

        row.addArrangedSubview(label)
        row.addArrangedSubview(control)
        row.addArrangedSubview(errorLabel)

        control.translatesAutoresizingMaskIntoConstraints = false
        let widthConstraint = control.widthAnchor.constraint(equalToConstant: 260)
        widthConstraint.isActive = true

        controls[input.name] = control
        controlsByIndex[index] = control
        controlWidthConstraints[input.name] = widthConstraint
        inputLabels[input.name] = label
        errorLabels[input.name] = errorLabel

        stackView.addArrangedSubview(row)
        applyStyle()
    }

    private func makeTextControl(for input: RecipeInput, index: Int) -> NSTextField {
        let field = NSTextField()
        field.font = .systemFont(ofSize: 12)
        field.placeholderString = placeholder(for: input)
        field.delegate = self
        field.tag = index

        if let value = input.defaultValue {
            field.stringValue = value
        }

        return field
    }

    private func makeChoiceControl(for input: RecipeInput, index: Int) -> NSPopUpButton {
        let popup = CommandAwarePopUpButton()
        popup.font = .systemFont(ofSize: 12)
        popup.tag = index
        popup.onCommand = { [weak self] selector in
            self?.handleCommand(at: index, selector: selector) ?? false
        }

        if !input.required {
            popup.addItem(withTitle: "")
        }
        input.options.forEach { popup.addItem(withTitle: $0) }

        let defaultValue = input.defaultValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !defaultValue.isEmpty, let itemIndex = popup.itemTitles.firstIndex(of: defaultValue) {
            popup.selectItem(at: itemIndex)
        } else if !input.required {
            popup.selectItem(withTitle: "")
        } else if popup.numberOfItems > 0 {
            popup.selectItem(at: 0)
        }

        popup.target = self
        popup.action = #selector(choiceValueChanged(_:))
        return popup
    }

    private func makeDateControl(for input: RecipeInput, index: Int) -> NSDatePicker {
        let picker = CommandAwareDatePicker()
        picker.font = .systemFont(ofSize: 12)
        picker.tag = index
        picker.datePickerStyle = .textFieldAndStepper
        picker.datePickerElements = [.yearMonthDay]
        picker.datePickerMode = .single
        picker.locale = Locale(identifier: "en_US_POSIX")
        picker.timeZone = TimeZone(secondsFromGMT: 0)
        picker.calendar = Calendar(identifier: .gregorian)
        picker.onCommand = { [weak self] selector in
            self?.handleCommand(at: index, selector: selector) ?? false
        }

        let defaultValue = input.defaultValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !defaultValue.isEmpty,
           let parsed = dateFormatter.date(from: defaultValue) {
            picker.dateValue = parsed
            dateHasExplicitValue[input.name] = true
        } else {
            picker.stringValue = ""
            dateHasExplicitValue[input.name] = false
        }

        picker.target = self
        picker.action = #selector(dateValueChanged(_:))
        return picker
    }

    private func placeholder(for input: RecipeInput) -> String {
        switch input.type {
        case .string:
            return input.required ? "Required text" : "Optional text"
        case .number:
            return input.required ? "Required number" : "Optional number"
        case .boolean:
            return "true/false"
        case .choice:
            return input.options.joined(separator: ", ")
        case .date:
            return "YYYY-MM-DD"
        }
    }

    @objc private func choiceValueChanged(_ sender: NSPopUpButton) {
        _ = sender.titleOfSelectedItem
        onValuesChanged?(collectedValues())
    }

    @objc private func dateValueChanged(_ sender: NSDatePicker) {
        guard let name = inputOrder[safe: sender.tag] else { return }
        dateHasExplicitValue[name] = true
        onValuesChanged?(collectedValues())
    }

    private func handleCommand(at index: Int, selector: Selector) -> Bool {
        if selector == #selector(NSResponder.insertNewline(_:)) {
            onSubmit?(collectedValues())
            return true
        }

        if selector == #selector(NSResponder.cancelOperation(_:)) {
            onCancel?()
            return true
        }

        if selector == #selector(NSResponder.insertTab(_:)) {
            if let next = controlsByIndex[index + 1] {
                window?.makeFirstResponder(next)
                return true
            }
            return false
        }

        if selector == #selector(NSResponder.insertBacktab(_:)) {
            if let previous = controlsByIndex[index - 1] {
                window?.makeFirstResponder(previous)
                return true
            }
            onBackTabFromFirstField?()
            return true
        }

        return false
    }
}

extension RecipeArgumentsPanelView: NSTextFieldDelegate {
    func controlTextDidChange(_ obj: Notification) {
        onValuesChanged?(collectedValues())
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        handleCommand(at: control.tag, selector: commandSelector)
    }
}

private final class CommandAwareDatePicker: NSDatePicker {
    var onCommand: ((Selector) -> Bool)?

    override func keyDown(with event: NSEvent) {
        if let selector = selector(for: event), onCommand?(selector) == true {
            return
        }
        super.keyDown(with: event)
    }
}

private final class CommandAwarePopUpButton: NSPopUpButton {
    var onCommand: ((Selector) -> Bool)?

    override func keyDown(with event: NSEvent) {
        if let selector = selector(for: event), onCommand?(selector) == true {
            return
        }
        super.keyDown(with: event)
    }
}

private func selector(for event: NSEvent) -> Selector? {
    switch event.keyCode {
    case UInt16(kVK_Return), UInt16(kVK_ANSI_KeypadEnter):
        return #selector(NSResponder.insertNewline(_:))
    case UInt16(kVK_Escape):
        return #selector(NSResponder.cancelOperation(_:))
    case UInt16(kVK_Tab):
        if event.modifierFlags.contains(.shift) {
            return #selector(NSResponder.insertBacktab(_:))
        }
        return #selector(NSResponder.insertTab(_:))
    default:
        return nil
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        guard index >= 0 && index < count else { return nil }
        return self[index]
    }
}
