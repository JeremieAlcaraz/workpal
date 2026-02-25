import AppKit
import Carbon

final class SpaceHoldController {
    var onHoldActivated: (() -> Void)?
    var onHoldReleased: (() -> Void)?
    var onQuickTap: (() -> Void)?

    private let holdDuration: TimeInterval
    private let disableAfterTypingWindow: TimeInterval
    private let excludedAppMatchers: Set<String>
    private let normalizedExcludedAppMatchers: Set<String>
    private let enableDebugLogs: Bool
    private let syntheticEventMarker: Int64 = 0x57504C53 // "WPLS"

    private var spaceHoldTimer: Timer?
    private var isSpaceDown = false
    private var didActivateFromCurrentSpaceHold = false
    private var isPostingSyntheticSpace = false
    private var spacePressToken: UInt64 = 0
    private var lastTypingAt: TimeInterval = 0

    init(
        holdDuration: TimeInterval,
        disableAfterTypingWindow: TimeInterval,
        excludedAppMatchers: Set<String> = [],
        enableDebugLogs: Bool = false
    ) {
        self.holdDuration = holdDuration
        self.disableAfterTypingWindow = disableAfterTypingWindow
        self.excludedAppMatchers = Set(excludedAppMatchers.map { $0.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) })
        self.normalizedExcludedAppMatchers = Set(self.excludedAppMatchers.map(Self.normalizedMatcher))
        self.enableDebugLogs = enableDebugLogs
    }

    func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        guard type == .keyDown || type == .keyUp else {
            return Unmanaged.passUnretained(event)
        }

        if event.getIntegerValueField(.eventSourceUserData) == syntheticEventMarker {
            return Unmanaged.passUnretained(event)
        }

        if isPostingSyntheticSpace {
            return Unmanaged.passUnretained(event)
        }

        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        let isSpace = keyCode == Int64(kVK_Space)
        let hasModifiers = event.flags.intersection([.maskCommand, .maskAlternate, .maskControl, .maskShift, .maskSecondaryFn]).isEmpty == false
        let now = ProcessInfo.processInfo.systemUptime

        if !isSpace && type == .keyDown {
            lastTypingAt = now
        }

        guard isSpace, !hasModifiers else {
            return Unmanaged.passUnretained(event)
        }

        if shouldBypassForFrontmostApp(event: event) {
            return Unmanaged.passUnretained(event)
        }

        switch type {
        case .keyDown:
            return onSpaceDown(now: now, event: event)
        case .keyUp:
            return onSpaceUp()
        default:
            return Unmanaged.passUnretained(event)
        }
    }

    func invalidateTimer() {
        spaceHoldTimer?.invalidate()
        spaceHoldTimer = nil
    }

    private func onSpaceDown(now: TimeInterval, event: CGEvent) -> Unmanaged<CGEvent>? {
        if disableAfterTypingWindow > 0, now - lastTypingAt < disableAfterTypingWindow {
            return Unmanaged.passUnretained(event)
        }

        if !isSpaceDown {
            isSpaceDown = true
            didActivateFromCurrentSpaceHold = false
            spacePressToken &+= 1
            let token = spacePressToken
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.spaceHoldTimer?.invalidate()
                self.spaceHoldTimer = Timer.scheduledTimer(withTimeInterval: self.holdDuration, repeats: false) { [weak self] _ in
                    guard let self else { return }
                    guard self.spacePressToken == token, self.isSpaceDown else { return }
                    self.didActivateFromCurrentSpaceHold = true
                    self.onHoldActivated?()
                }
            }
        }

        return nil
    }

    private func onSpaceUp() -> Unmanaged<CGEvent>? {
        isSpaceDown = false
        spacePressToken &+= 1

        DispatchQueue.main.async { [weak self] in
            self?.spaceHoldTimer?.invalidate()
        }

        if didActivateFromCurrentSpaceHold {
            didActivateFromCurrentSpaceHold = false
            onHoldReleased?()
        } else {
            onQuickTap?()
            postSyntheticSpace()
        }

        return nil
    }

    private func postSyntheticSpace() {
        guard let source = CGEventSource(stateID: .combinedSessionState) else { return }
        isPostingSyntheticSpace = true
        let down = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_Space), keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_Space), keyDown: false)
        down?.setIntegerValueField(.eventSourceUserData, value: syntheticEventMarker)
        up?.setIntegerValueField(.eventSourceUserData, value: syntheticEventMarker)
        down?.post(tap: .cgAnnotatedSessionEventTap)
        up?.post(tap: .cgAnnotatedSessionEventTap)
        isPostingSyntheticSpace = false
    }

    private func shouldBypassForFrontmostApp(event: CGEvent) -> Bool {
        guard !excludedAppMatchers.isEmpty else { return false }

        var candidates: [NSRunningApplication] = []

        if let frontmost = NSWorkspace.shared.frontmostApplication {
            candidates.append(frontmost)
        }
        if let menuOwner = NSWorkspace.shared.menuBarOwningApplication {
            candidates.append(menuOwner)
        }

        let targetPID = event.getIntegerValueField(.eventTargetUnixProcessID)
        if targetPID > 0, let targetApp = NSRunningApplication(processIdentifier: pid_t(targetPID)) {
            candidates.append(targetApp)
        }

        let sourcePID = event.getIntegerValueField(.eventSourceUnixProcessID)
        if sourcePID > 0, let sourceApp = NSRunningApplication(processIdentifier: pid_t(sourcePID)) {
            candidates.append(sourceApp)
        }

        for app in candidates {
            let bundleID = app.bundleIdentifier?.lowercased() ?? ""
            let appName = app.localizedName?.lowercased() ?? ""
            let executableName = app.executableURL?.deletingPathExtension().lastPathComponent.lowercased() ?? ""
            let matched = matchesExcludedApp(bundleID: bundleID, appName: appName, executableName: executableName)
            if enableDebugLogs {
                Log.debug("Space candidate app: name=\(appName) bundle=\(bundleID) exec=\(executableName) pid=\(app.processIdentifier) matched=\(matched)", module: "Input")
            }
            if matched {
                if enableDebugLogs {
                    Log.info("Space bypass active for app: \(appName) (\(bundleID))", module: "Input")
                }
                return true
            }
        }

        if enableDebugLogs {
            let targetPID = event.getIntegerValueField(.eventTargetUnixProcessID)
            let sourcePID = event.getIntegerValueField(.eventSourceUnixProcessID)
            Log.debug("No bypass match for Space event (targetPID=\(targetPID), sourcePID=\(sourcePID))", module: "Input")
        }

        return false
    }

    private func matchesExcludedApp(bundleID: String, appName: String, executableName: String) -> Bool {
        if excludedAppMatchers.contains(where: { matcher in
            bundleID.contains(matcher) || appName.contains(matcher) || executableName.contains(matcher)
        }) {
            return true
        }

        let normalizedBundle = Self.normalizedMatcher(bundleID)
        let normalizedName = Self.normalizedMatcher(appName)
        let normalizedExec = Self.normalizedMatcher(executableName)

        return normalizedExcludedAppMatchers.contains(where: { matcher in
            normalizedBundle.contains(matcher) || normalizedName.contains(matcher) || normalizedExec.contains(matcher)
        })
    }

    private static func normalizedMatcher(_ value: String) -> String {
        value
            .lowercased()
            .unicodeScalars
            .filter { CharacterSet.alphanumerics.contains($0) }
            .map(String.init)
            .joined()
    }
}
