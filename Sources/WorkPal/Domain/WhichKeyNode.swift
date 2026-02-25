import Foundation

final class WhichKeyNode {
    let title: String
    let action: (() -> Void)?
    var children: [String: WhichKeyNode]

    init(title: String, action: (() -> Void)? = nil, children: [String: WhichKeyNode] = [:]) {
        self.title = title
        self.action = action
        self.children = children
    }
}
