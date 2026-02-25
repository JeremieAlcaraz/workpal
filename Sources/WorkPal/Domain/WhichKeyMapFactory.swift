import Foundation

enum WhichKeyMapFactory {
    static func makeDefaultMap() -> WhichKeyNode {
        let root = WhichKeyNode(title: "Root")
        root.children = [
            "g": WhichKeyNode(
                title: "Go",
                children: [
                    "p": WhichKeyNode(title: "Open Palette", action: { print("Action: Open Palette") }),
                    "t": WhichKeyNode(title: "Toggle Theme", action: { print("Action: Toggle Theme") })
                ]
            ),
            "o": WhichKeyNode(
                title: "Open",
                children: [
                    "r": WhichKeyNode(title: "Recent Items", action: { print("Action: Open Recent Items") }),
                    "n": WhichKeyNode(title: "Notes", action: { print("Action: Open Notes") })
                ]
            ),
            "s": WhichKeyNode(
                title: "Search",
                children: [
                    "w": WhichKeyNode(title: "Search Web", action: { print("Action: Search Web") }),
                    "f": WhichKeyNode(title: "Search Files", action: { print("Action: Search Files") })
                ]
            )
        ]
        return root
    }
}
