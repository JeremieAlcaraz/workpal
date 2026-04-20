import AppKit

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
    private var fields: [String: NSTextField] = [:]
    private var fieldsByIndex: [Int: NSTextField] = [:]
    private var inputLabels: [String: NSTextField] = [:]
    private var errorLabels: [String: NSTextField] = [:]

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

        if let firstName = inputOrder.first {
            fields[firstName]?.nextKeyView = nil
        }
    }

    func collectedValues() -> [String: String] {
        var values: [String: String] = [:]
        for name in inputOrder {
            values[name] = fields[name]?.stringValue ?? ""
        }
        return values
    }

    func focusFirstField() {
        guard let first = inputOrder.first, let field = fields[first] else { return }
        window?.makeFirstResponder(field)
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
            if let field = fields[name] {
                for constraint in field.constraints where constraint.firstAttribute == .width {
                    constraint.constant = isInline ? 110 : 260
                }
            }
        }
    }

    private func clearRows() {
        for view in stackView.arrangedSubviews where view !== titleLabel {
            stackView.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        inputOrder.removeAll()
        fields.removeAll()
        fieldsByIndex.removeAll()
        inputLabels.removeAll()
        errorLabels.removeAll()
    }

    private func addRow(for input: RecipeInput) {
        inputOrder.append(input.name)

        let row = NSStackView()
        row.orientation = .vertical
        row.spacing = 4
        row.alignment = .leading

        let label = NSTextField(labelWithString: input.name)
        label.font = .systemFont(ofSize: 11, weight: .medium)
        label.textColor = .labelColor

        let field = NSTextField()
        field.font = .systemFont(ofSize: 12)
        field.placeholderString = placeholder(for: input)
        field.delegate = self
        field.tag = inputOrder.count - 1
        if let value = input.defaultValue {
            field.stringValue = value
        }

        let errorLabel = NSTextField(labelWithString: "")
        errorLabel.font = .systemFont(ofSize: 10)
        errorLabel.textColor = .systemRed
        errorLabel.isHidden = true

        row.addArrangedSubview(label)
        row.addArrangedSubview(field)
        row.addArrangedSubview(errorLabel)

        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(equalToConstant: 260).isActive = true

        fields[input.name] = field
        fieldsByIndex[field.tag] = field
        inputLabels[input.name] = label
        errorLabels[input.name] = errorLabel

        stackView.addArrangedSubview(row)
        applyStyle()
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
}

extension RecipeArgumentsPanelView: NSTextFieldDelegate {
    func controlTextDidChange(_ obj: Notification) {
        onValuesChanged?(collectedValues())
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.insertNewline(_:)) {
            onSubmit?(collectedValues())
            return true
        }
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            onCancel?()
            return true
        }
        if commandSelector == #selector(NSResponder.insertTab(_:)) {
            guard let field = control as? NSTextField else { return false }
            if let next = fieldsByIndex[field.tag + 1] {
                window?.makeFirstResponder(next)
                return true
            }
            return false
        }
        if commandSelector == #selector(NSResponder.insertBacktab(_:)) {
            guard let field = control as? NSTextField else { return false }
            if let previous = fieldsByIndex[field.tag - 1] {
                window?.makeFirstResponder(previous)
                return true
            }
            onBackTabFromFirstField?()
            return true
        }
        return false
    }
}
