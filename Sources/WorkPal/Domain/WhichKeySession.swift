import Foundation

enum WhichKeyInputOutcome {
    case awaiting
    case triggered
    case invalid
}

final class WhichKeySession {
    private let root: WhichKeyNode
    private(set) var sequence: [String] = []

    init(root: WhichKeyNode) {
        self.root = root
    }

    func reset() {
        sequence.removeAll()
    }

    func backspace() {
        guard !sequence.isEmpty else { return }
        sequence.removeLast()
    }

    func handleKey(_ key: String) -> WhichKeyInputOutcome {
        sequence.append(key)
        guard let node = nodeForCurrentSequence() else {
            sequence.removeAll()
            return .invalid
        }

        if let action = node.action {
            action()
            return .triggered
        }

        return .awaiting
    }

    func currentNode() -> WhichKeyNode {
        nodeForCurrentSequence() ?? root
    }

    private func nodeForCurrentSequence() -> WhichKeyNode? {
        var current = root
        for key in sequence {
            guard let next = current.children[key] else { return nil }
            current = next
        }
        return current
    }
}
