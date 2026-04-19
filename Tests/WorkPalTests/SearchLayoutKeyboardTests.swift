import AppKit
import Testing
@testable import WorkPal

@Test
@MainActor
func searchLayoutTabRequestsArgumentsPanel() {
    let layout = SearchLayoutView()
    var called = false
    layout.onTabRequested = { called = true }

    let handled = layout.control(NSTextField(), textView: NSTextView(), doCommandBy: #selector(NSResponder.insertTab(_:)))

    #expect(handled == true)
    #expect(called == true)
}

@Test
@MainActor
func searchLayoutBackTabRequestsReturnToLine() {
    let layout = SearchLayoutView()
    var called = false
    layout.onBackTabRequested = { called = true }

    let handled = layout.control(NSTextField(), textView: NSTextView(), doCommandBy: #selector(NSResponder.insertBacktab(_:)))

    #expect(handled == true)
    #expect(called == true)
}
