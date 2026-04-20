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
    var onMoveSelectionRequested: ((Int) -> Void)?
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

    private let fieldsStackView: NSStackView = {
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
    private var inlineAvailableWidth: CGFloat = 340
    private var inputOrder: [String] = []
    private var inputByName: [String: RecipeInput] = [:]
    private var controls: [String: NSControl] = [:]
    private var controlsByIndex: [Int: NSControl] = [:]
    private var controlWidthConstraints: [String: NSLayoutConstraint] = [:]
    private var inputLabels: [String: NSTextField] = [:]
    private var errorLabels: [String: NSTextField] = [:]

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
        stackView.addArrangedSubview(fieldsStackView)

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

    func setInlineAvailableWidth(_ width: CGFloat) {
        // Clamp to a sane range to avoid runaway growth feedback loops.
        // Keep a larger upper bound so 2-3 fields stay readable.
        inlineAvailableWidth = min(700, max(120, width))
        if presentationStyle == .inline {
            applyStyle()
        }
    }

    func configure(for recipe: Recipe?) {
        clearRows()
        currentRecipeID = recipe?.id

        guard let recipe else {
            visibleInputCount = 0
            isHidden = true
            return
        }

        let baseInputs = Array(recipe.inputs.prefix(3))
        let inputs = orderedInputs(baseInputs)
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
                values[name] = control.stringValue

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

        stackView.orientation = isInline ? .horizontal : .vertical
        stackView.alignment = isInline ? .centerY : .leading

        fieldsStackView.orientation = isInline ? .horizontal : .vertical
        fieldsStackView.spacing = isInline ? 10 : 8
        fieldsStackView.alignment = isInline ? .centerY : .leading

        let inlineWidths = isInline ? inlineControlWidths() : [:]

        for name in inputOrder {
            inputLabels[name]?.isHidden = isInline
            errorLabels[name]?.isHidden = isInline || (errorLabels[name]?.stringValue.isEmpty ?? true)
            controlWidthConstraints[name]?.constant = isInline ? (inlineWidths[name] ?? 110) : 260
        }
    }

    private func clearRows() {
        for view in fieldsStackView.arrangedSubviews {
            fieldsStackView.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        inputOrder.removeAll()
        inputByName.removeAll()
        controls.removeAll()
        controlsByIndex.removeAll()
        controlWidthConstraints.removeAll()
        inputLabels.removeAll()
        errorLabels.removeAll()
    }

    private func orderedInputs(_ inputs: [RecipeInput]) -> [RecipeInput] {
        guard presentationStyle == .inline else { return inputs }

        return inputs
            .enumerated()
            .sorted { lhs, rhs in
                let l = inlinePriority(for: lhs.element.type)
                let r = inlinePriority(for: rhs.element.type)
                if l != r { return l < r }
                return lhs.offset < rhs.offset
            }
            .map(\.element)
    }

    private func inlinePriority(for type: RecipeInputType) -> Int {
        switch type {
        case .string, .number, .boolean:
            return 0
        case .choice:
            return 1
        case .date:
            return 2
        }
    }

    private func inlineControlWidths() -> [String: CGFloat] {
        guard !inputOrder.isEmpty else { return [:] }

        let spacing = CGFloat(max(0, inputOrder.count - 1)) * 10
        let available = max(140, inlineAvailableWidth - spacing)

        var widths: [String: CGFloat] = [:]
        var minWidths: [String: CGFloat] = [:]
        var sumPreferred: CGFloat = 0
        var sumMinimum: CGFloat = 0

        for name in inputOrder {
            let inputType = inputByName[name]?.type ?? .string
            let minW = minimumInlineWidth(for: inputType)
            let prefW = preferredInlineWidth(for: inputType)
            minWidths[name] = minW
            widths[name] = prefW
            sumMinimum += minW
            sumPreferred += prefW
        }

        if available < sumMinimum {
            let scale = max(0.45, available / max(1, sumMinimum))
            for name in inputOrder {
                guard let minW = minWidths[name] else { continue }
                widths[name] = max(56, minW * scale)
            }
            return widths
        }

        if available < sumPreferred {
            var overflow = sumPreferred - available
            let shrinkOrder = inputOrder.sorted { lhs, rhs in
                shrinkPriority(for: inputByName[lhs]?.type ?? .string) > shrinkPriority(for: inputByName[rhs]?.type ?? .string)
            }

            for name in shrinkOrder where overflow > 0 {
                guard let current = widths[name], let minW = minWidths[name] else { continue }
                let capacity = max(0, current - minW)
                let reduction = min(capacity, overflow)
                widths[name] = current - reduction
                overflow -= reduction
            }
        }

        // Intentionally do not expand beyond preferred widths in inline mode.
        // This keeps fields visually stable across repeated selection/filter cycles.
        return widths
    }

    private func minimumInlineWidth(for type: RecipeInputType) -> CGFloat {
        switch type {
        case .string, .number, .boolean:
            return 110
        case .choice:
            return 100
        case .date:
            return 120
        }
    }

    private func preferredInlineWidth(for type: RecipeInputType) -> CGFloat {
        switch type {
        case .string, .number, .boolean:
            return 190
        case .choice:
            return 140
        case .date:
            return 150
        }
    }

    private func shrinkPriority(for type: RecipeInputType) -> Int {
        switch type {
        case .string, .number, .boolean:
            return 3
        case .date:
            return 2
        case .choice:
            return 1
        }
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

        fieldsStackView.addArrangedSubview(row)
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

    private func makeDateControl(for input: RecipeInput, index: Int) -> NSControl {
        let field = CommandAwareDateField(formatter: dateFormatter)
        field.font = .systemFont(ofSize: 12)
        field.tag = index
        field.placeholderString = "YYYY-MM-DD"
        field.onCommand = { [weak self] selector in
            self?.handleCommand(at: index, selector: selector) ?? false
        }
        field.onValueChanged = { [weak self] in
            self?.onValuesChanged?(self?.collectedValues() ?? [:])
        }

        let defaultValue = input.defaultValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        field.stringValue = defaultValue

        return field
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


    private func handleCommand(at index: Int, selector: Selector) -> Bool {
        if selector == #selector(NSResponder.insertNewline(_:)) {
            let isCommandReturn = NSApp.currentEvent?.modifierFlags.contains(.command) == true
            if isCommandReturn {
                onSubmit?(collectedValues())
                return true
            }

            if let dateField = controlsByIndex[index] as? CommandAwareDateField,
               !dateField.isCalendarPopoverShown {
                dateField.openCalendarPopoverForKeyboard()
                return true
            }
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

        if selector == #selector(NSResponder.moveUp(_:)) {
            onMoveSelectionRequested?(-1)
            return true
        }

        if selector == #selector(NSResponder.moveDown(_:)) {
            onMoveSelectionRequested?(1)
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

private final class CommandAwareDateField: NSControl {
    var isCalendarPopoverShown: Bool { popover.isShown }

    func openCalendarPopoverForKeyboard() {
        window?.makeFirstResponder(self)
        if !popover.isShown {
            togglePopover()
        }
    }

    var onCommand: ((Selector) -> Bool)?
    var onValueChanged: (() -> Void)?

    var placeholderString: String? {
        didSet { updateDisplay() }
    }

    override var font: NSFont? {
        didSet {
            textField.font = font
            calendarButton.font = font
        }
    }

    override var stringValue: String {
        get {
            guard hasExplicitValue else { return "" }
            return dateFormatter.string(from: selectedDate)
        }
        set {
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                hasExplicitValue = false
                selectedDate = Date()
            } else if let parsed = dateFormatter.date(from: trimmed) {
                hasExplicitValue = true
                selectedDate = parsed
            } else {
                hasExplicitValue = false
                selectedDate = Date()
            }
            updateDisplay()
        }
    }

    private let dateFormatter: DateFormatter
    private let textField = NSTextField()
    private let calendarButton = NSButton()
    private let popover = NSPopover()
    private let popoverPicker = CommandAwareDatePicker()

    private var hasExplicitValue = false
    private var selectedDate = Date()

    init(formatter: DateFormatter) {
        self.dateFormatter = formatter
        super.init(frame: .zero)
        setup()
    }

    required init?(coder: NSCoder) {
        self.dateFormatter = DateFormatter()
        super.init(coder: coder)
        setup()
    }

    override var acceptsFirstResponder: Bool { true }

    override func becomeFirstResponder() -> Bool {
        updateDisplay()
        needsDisplay = true
        return true
    }

    override func resignFirstResponder() -> Bool {
        updateDisplay()
        needsDisplay = true
        return true
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == UInt16(kVK_Return) || event.keyCode == UInt16(kVK_ANSI_KeypadEnter) {
            if event.modifierFlags.contains(.command) {
                if onCommand?(#selector(NSResponder.insertNewline(_:))) == true {
                    return
                }
            }

            if !popover.isShown {
                togglePopover()
                return
            }
        }

        if let selector = selector(for: event), onCommand?(selector) == true {
            return
        }

        if event.keyCode == UInt16(kVK_Space) {
            togglePopover()
            return
        }

        super.keyDown(with: event)
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        togglePopover()
    }

    private func setup() {
        wantsLayer = true
        layer?.cornerRadius = 6
        layer?.borderWidth = 1
        layer?.masksToBounds = false

        translatesAutoresizingMaskIntoConstraints = false

        textField.isBezeled = false
        textField.drawsBackground = false
        textField.isEditable = false
        textField.isSelectable = false
        textField.lineBreakMode = .byTruncatingTail
        textField.textColor = .labelColor
        textField.font = .systemFont(ofSize: 12)
        textField.translatesAutoresizingMaskIntoConstraints = false

        calendarButton.bezelStyle = .texturedRounded
        calendarButton.isBordered = false
        calendarButton.imagePosition = .imageOnly
        calendarButton.image = NSImage(systemSymbolName: "calendar", accessibilityDescription: "Calendar")
        calendarButton.contentTintColor = .secondaryLabelColor
        calendarButton.target = self
        calendarButton.action = #selector(onCalendarClicked)
        calendarButton.translatesAutoresizingMaskIntoConstraints = false

        addSubview(textField)
        addSubview(calendarButton)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 28),
            textField.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            textField.centerYAnchor.constraint(equalTo: centerYAnchor),
            textField.trailingAnchor.constraint(equalTo: calendarButton.leadingAnchor, constant: -6),
            calendarButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            calendarButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            calendarButton.widthAnchor.constraint(equalToConstant: 16),
            calendarButton.heightAnchor.constraint(equalToConstant: 16)
        ])

        popover.behavior = .transient
        popover.animates = true

        let vc = NSViewController()
        let content = NSView(frame: .zero)
        content.wantsLayer = true
        content.layer?.backgroundColor = NSColor.clear.cgColor

        popover.appearance = NSAppearance(named: .darkAqua)

        popoverPicker.datePickerStyle = .clockAndCalendar
        popoverPicker.datePickerElements = [.yearMonthDay]
        popoverPicker.datePickerMode = .single
        popoverPicker.locale = Locale(identifier: "en_US_POSIX")
        popoverPicker.timeZone = TimeZone(secondsFromGMT: 0)
        popoverPicker.calendar = Calendar(identifier: .gregorian)
        popoverPicker.textColor = .labelColor
        popoverPicker.drawsBackground = false
        popoverPicker.target = self
        popoverPicker.action = #selector(onPopoverDateChanged)
        popoverPicker.onConfirm = { [weak self] in
            self?.confirmPopoverSelection()
        }
        popoverPicker.onSubmitRequested = { [weak self] in
            guard let self else { return }
            _ = self.onCommand?(#selector(NSResponder.insertNewline(_:)))
        }
        popoverPicker.translatesAutoresizingMaskIntoConstraints = false

        let inset: CGFloat = 8
        let pickerSize = popoverPicker.fittingSize

        content.addSubview(popoverPicker)
        NSLayoutConstraint.activate([
            popoverPicker.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            popoverPicker.centerYAnchor.constraint(equalTo: content.centerYAnchor),
            popoverPicker.widthAnchor.constraint(equalToConstant: pickerSize.width),
            popoverPicker.heightAnchor.constraint(equalToConstant: pickerSize.height)
        ])

        // Size from picker's natural footprint + uniform padding on all sides.
        let targetSize = NSSize(
            width: max(190, pickerSize.width + (inset * 2)),
            height: max(200, pickerSize.height + (inset * 2))
        )
        content.frame = NSRect(origin: .zero, size: targetSize)

        vc.view = content
        vc.preferredContentSize = targetSize
        popover.contentSize = targetSize
        popover.contentViewController = vc

        updateDisplay()
    }

    @objc private func onCalendarClicked() {
        window?.makeFirstResponder(self)
        togglePopover()
    }

    @objc private func onPopoverDateChanged() {
        confirmPopoverSelection()
    }

    private func confirmPopoverSelection() {
        selectedDate = popoverPicker.dateValue
        hasExplicitValue = true
        updateDisplay()
        onValueChanged?()
        popover.performClose(nil)
    }

    private func togglePopover() {
        popoverPicker.dateValue = selectedDate
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: bounds, of: self, preferredEdge: .maxY)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.popover.contentViewController?.view.window?.makeFirstResponder(self.popoverPicker)
            }
        }
    }

    private func updateDisplay() {
        textField.stringValue = hasExplicitValue
            ? dateFormatter.string(from: selectedDate)
            : (placeholderString ?? "")
        textField.textColor = hasExplicitValue ? .labelColor : .placeholderTextColor

        let isFocused = window?.firstResponder === self
        layer?.borderColor = (isFocused
            ? NSColor.white.withAlphaComponent(0.95)
            : NSColor.separatorColor.withAlphaComponent(0.75)).cgColor
        layer?.borderWidth = isFocused ? 1.5 : 1
        layer?.shadowColor = NSColor.white.cgColor
        layer?.shadowOpacity = isFocused ? 0.55 : 0
        layer?.shadowRadius = isFocused ? 6 : 0
        layer?.shadowOffset = .zero
    }
}

private final class CommandAwareDatePicker: NSDatePicker {
    var onConfirm: (() -> Void)?
    var onSubmitRequested: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        if event.keyCode == UInt16(kVK_Return) || event.keyCode == UInt16(kVK_ANSI_KeypadEnter) {
            onConfirm?()
            if event.modifierFlags.contains(.command) {
                onSubmitRequested?()
            }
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
    case UInt16(kVK_UpArrow):
        return #selector(NSResponder.moveUp(_:))
    case UInt16(kVK_DownArrow):
        return #selector(NSResponder.moveDown(_:))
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
