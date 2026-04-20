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
    var isCalendarPopoverShown: Bool { calendarPanel?.isVisible == true }

    func openCalendarPopoverForKeyboard() {
        window?.makeFirstResponder(self)
        if !isCalendarPopoverShown {
            showCalendarPanel()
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
    private let calendarPicker = NSDatePicker()

    private var calendarPanel: NSPanel?
    private var localMonitor: Any?
    private var globalMonitor: Any?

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

    deinit {
        removeEventMonitors()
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
        if event.keyCode == UInt16(kVK_Escape), isCalendarPopoverShown {
            hideCalendarPanel()
            return
        }

        if event.keyCode == UInt16(kVK_Return) || event.keyCode == UInt16(kVK_ANSI_KeypadEnter) {
            if !isCalendarPopoverShown {
                showCalendarPanel()
                return
            }
        }

        if let selector = selector(for: event), onCommand?(selector) == true {
            return
        }

        if event.keyCode == UInt16(kVK_Space) {
            if isCalendarPopoverShown {
                hideCalendarPanel()
            } else {
                showCalendarPanel()
            }
            return
        }

        super.keyDown(with: event)
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        if isCalendarPopoverShown {
            hideCalendarPanel()
        } else {
            showCalendarPanel()
        }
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

        calendarPicker.datePickerStyle = .clockAndCalendar
        calendarPicker.datePickerElements = [.yearMonthDay]
        calendarPicker.datePickerMode = .single
        calendarPicker.locale = Locale(identifier: "en_US_POSIX")
        calendarPicker.timeZone = TimeZone(secondsFromGMT: 0)
        calendarPicker.calendar = Calendar(identifier: .gregorian)
        calendarPicker.textColor = .labelColor
        calendarPicker.drawsBackground = false
        calendarPicker.target = self
        calendarPicker.action = #selector(onCalendarDateChanged)

        updateDisplay()
    }

    @objc private func onCalendarClicked() {
        window?.makeFirstResponder(self)
        if isCalendarPopoverShown {
            hideCalendarPanel()
        } else {
            showCalendarPanel()
        }
    }

    @objc private func onCalendarDateChanged() {
        selectedDate = calendarPicker.dateValue
        hasExplicitValue = true
        updateDisplay()
        onValueChanged?()
        hideCalendarPanel()
    }

    private func showCalendarPanel() {
        guard let hostWindow = window else { return }

        let panel = ensureCalendarPanel()
        calendarPicker.dateValue = selectedDate
        positionCalendarPanel(panel, in: hostWindow)

        if panel.parent !== hostWindow {
            hostWindow.addChildWindow(panel, ordered: .above)
        }

        panel.orderFront(nil)
        installEventMonitors()
        updateDisplay()
    }

    private func hideCalendarPanel() {
        guard let panel = calendarPanel else { return }
        removeEventMonitors()

        if let hostWindow = window, panel.parent === hostWindow {
            hostWindow.removeChildWindow(panel)
        }

        panel.orderOut(nil)
        updateDisplay()
    }

    private func ensureCalendarPanel() -> NSPanel {
        if let calendarPanel {
            return calendarPanel
        }

        let size = NSSize(width: 220, height: 220)
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.transient, .moveToActiveSpace]

        let content = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
        content.material = .hudWindow
        content.blendingMode = .withinWindow
        content.state = .active
        content.wantsLayer = true
        content.layer?.cornerRadius = 12
        content.layer?.cornerCurve = .continuous
        content.layer?.borderWidth = 1
        content.layer?.borderColor = NSColor.white.withAlphaComponent(0.16).cgColor
        content.translatesAutoresizingMaskIntoConstraints = false

        calendarPicker.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(calendarPicker)

        NSLayoutConstraint.activate([
            calendarPicker.topAnchor.constraint(equalTo: content.topAnchor, constant: 8),
            calendarPicker.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 8),
            calendarPicker.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -8),
            calendarPicker.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -8)
        ])

        panel.contentView = content
        self.calendarPanel = panel
        return panel
    }

    private func positionCalendarPanel(_ panel: NSPanel, in hostWindow: NSWindow) {
        let panelSize = panel.frame.size
        let fieldInWindow = convert(bounds, to: nil)
        let fieldOnScreen = hostWindow.convertToScreen(fieldInWindow)

        let visibleFrame = hostWindow.screen?.visibleFrame
            ?? NSScreen.main?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        var x = fieldOnScreen.minX
        var y = fieldOnScreen.minY - panelSize.height - 8

        if x + panelSize.width > visibleFrame.maxX - 8 {
            x = visibleFrame.maxX - panelSize.width - 8
        }
        x = max(visibleFrame.minX + 8, x)

        if y < visibleFrame.minY + 8 {
            y = fieldOnScreen.maxY + 8
        }
        if y + panelSize.height > visibleFrame.maxY - 8 {
            y = visibleFrame.maxY - panelSize.height - 8
        }

        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }

    private func installEventMonitors() {
        guard localMonitor == nil, globalMonitor == nil else { return }

        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown]) { [weak self] event in
            guard let self else { return event }
            guard self.isCalendarPopoverShown else { return event }

            if event.type == .keyDown, event.keyCode == UInt16(kVK_Escape) {
                self.hideCalendarPanel()
                return nil
            }

            if event.window === self.calendarPanel {
                return event
            }

            if let hostWindow = self.window, event.window === hostWindow {
                let local = self.convert(event.locationInWindow, from: nil)
                if self.bounds.contains(local) {
                    return event
                }
            }

            self.hideCalendarPanel()
            return event
        }

        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
            self?.hideCalendarPanel()
        }
    }

    private func removeEventMonitors() {
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
        }
    }

    private func updateDisplay() {
        textField.stringValue = hasExplicitValue
            ? dateFormatter.string(from: selectedDate)
            : (placeholderString ?? "")
        textField.textColor = hasExplicitValue ? .labelColor : .placeholderTextColor

        let isFocused = window?.firstResponder === self || isCalendarPopoverShown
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
