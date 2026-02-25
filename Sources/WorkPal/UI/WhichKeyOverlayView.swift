import AppKit

final class WhichKeyOverlayView: NSView {
    var onKeyPress: ((NSEvent) -> Void)?

    private let titleLabel = NSTextField(labelWithString: "Leader Mode")
    private let sequenceLabel = NSTextField(labelWithString: "Sequence: <none>")
    private let statusLabel = NSTextField(labelWithString: "Type keys to navigate, Esc to close")
    private let hintsLabel = NSTextField(labelWithString: "")

    override var acceptsFirstResponder: Bool { true }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = CatppuccinFrappeTheme.base.cgColor
        layer?.cornerRadius = 16
        layer?.borderWidth = 1
        layer?.borderColor = CatppuccinFrappeTheme.mauve.withAlphaComponent(0.45).cgColor
        GlowEffects.applyAnimatedTriColorGlow(to: self, cornerRadius: 16)

        titleLabel.font = NSFont.systemFont(ofSize: 23, weight: .semibold)
        titleLabel.textColor = CatppuccinFrappeTheme.blue
        titleLabel.frame = NSRect(x: 24, y: 196, width: 700, height: 32)

        sequenceLabel.font = NSFont.monospacedSystemFont(ofSize: 14, weight: .medium)
        sequenceLabel.textColor = CatppuccinFrappeTheme.text
        sequenceLabel.frame = NSRect(x: 24, y: 166, width: 700, height: 24)

        statusLabel.font = NSFont.systemFont(ofSize: 13, weight: .regular)
        statusLabel.textColor = CatppuccinFrappeTheme.subtext0
        statusLabel.frame = NSRect(x: 24, y: 146, width: 700, height: 20)

        hintsLabel.font = NSFont.monospacedSystemFont(ofSize: 15, weight: .regular)
        hintsLabel.textColor = CatppuccinFrappeTheme.text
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
