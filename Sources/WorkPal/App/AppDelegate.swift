import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let coordinator = ApplicationCoordinator()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Global hotkeys and the Space-hold mode need Accessibility: say so instead of failing silently.
        Log.info("Accessibility trusted: \(AXIsProcessTrusted())", module: "App")
        fflush(stdout)
        coordinator.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator.stop()
    }
}
