import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let coordinator = ApplicationCoordinator()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Global hotkeys and the Space-hold mode need Accessibility: say so instead of failing silently.
        Log.info("Accessibility trusted: \(AXIsProcessTrusted())", module: "App")
        // The Space-hold keyboard tap also needs Input Monitoring; ask macOS to list WorkPal there.
        if !CGPreflightListenEventAccess() { CGRequestListenEventAccess() }
        Log.info("Input Monitoring granted: \(CGPreflightListenEventAccess())", module: "App")
        // Intercepting keys (active event tap) is checked against PostEvent, not just Accessibility.
        if !CGPreflightPostEventAccess() { CGRequestPostEventAccess() }
        Log.info("Post event granted: \(CGPreflightPostEventAccess())", module: "App")
        fflush(stdout)
        coordinator.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator.stop()
    }
}
