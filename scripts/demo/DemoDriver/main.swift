// DemoDriver: records a scripted WorkPal demo.
// It covers the screen with a neutral backdrop (below WorkPal's floating panels, above every
// other window), parks the cursor, starts `screencapture -v`, replays the keyboard scenario with
// CGEvent (real key down/up, so a Space hold is a true hold), then quits.
// Needs Accessibility (to post keys) and Screen Recording (for screencapture, its child).
// Usage: DemoDriver <scenario.json> <out.mov>

import AppKit
import CoreGraphics

struct Step: Decodable {
    var wait: Double?
    var chord: [String]?
    var key: String?
    var type: String?
    var hold: String?
    var ms: Int?
    var activate: String?
    var times: Int?
    var down: String?
    var up: String?
}

struct Scenario: Decodable {
    var duration: Int
    /// Optional recorder command; {out} and {duration} are replaced. Default: screencapture.
    var recorder: [String]?
    var steps: [Step]
}

// ANSI virtual key codes. The typed character is also attached as a Unicode string, so the
// result does not depend on the keyboard layout (AZERTY and QWERTY give the same text).
let keyCodes: [String: CGKeyCode] = [
    "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11,
    "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21,
    "6": 22, "5": 23, "9": 25, "7": 26, "8": 28, "0": 29, "o": 31, "u": 32, "i": 34, "p": 35,
    "l": 37, "j": 38, "k": 40, "n": 45, "m": 46, ".": 47, "-": 27, "/": 44,
    "return": 36, "tab": 48, "space": 49, "delete": 51, "escape": 53,
    "left": 123, "right": 124, "down": 125, "up": 126,
]
let modifierFlags: [String: CGEventFlags] = [
    "cmd": .maskCommand, "alt": .maskAlternate, "ctrl": .maskControl, "shift": .maskShift,
]

func post(_ code: CGKeyCode, down: Bool, flags: CGEventFlags = [], text: String? = nil) {
    guard let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down) else { return }
    event.flags = flags
    if let text {
        let utf16 = Array(text.utf16)
        event.keyboardSetUnicodeString(stringLength: utf16.count, unicodeString: utf16)
    }
    event.post(tap: .cghidEventTap)
}

func tap(_ code: CGKeyCode, flags: CGEventFlags = [], text: String? = nil) {
    post(code, down: true, flags: flags, text: text)
    usleep(30_000)
    post(code, down: false, flags: flags, text: text)
    usleep(40_000)
}

func code(for name: String) -> CGKeyCode {
    guard let code = keyCodes[name.lowercased()] else {
        FileHandle.standardError.write("unknown key: \(name)\n".data(using: .utf8)!)
        exit(2)
    }
    return code
}

func run(_ step: Step) {
    if let wait = step.wait { usleep(useconds_t(wait * 1_000_000)) }
    if let bundleID = step.activate {
        // Give the app the focus first: a hotkey fired while another app is key can lose its panel.
        DispatchQueue.main.sync {
            _ = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first?
                .activate(options: [])
        }
        usleep(300_000)
    }
    if let chord = step.chord, let last = chord.last {
        let flags = chord.dropLast().reduce(CGEventFlags()) { $0.union(modifierFlags[$1] ?? []) }
        tap(code(for: last), flags: flags)
    }
    if let key = step.key { for _ in 0..<(step.times ?? 1) { tap(code(for: key)) } }
    if let text = step.type {
        for char in text {
            let s = String(char)
            tap(keyCodes[s.lowercased()] ?? (s == " " ? 49 : 0), text: s)
            usleep(70_000) // human-ish typing rhythm
        }
    }
    // down/up: keep a key pressed across other steps (WorkPal shows which-key only while Space is held).
    if let down = step.down { post(code(for: down), down: true) }
    if let up = step.up { post(code(for: up), down: false) }
    if let hold = step.hold {
        let c = code(for: hold)
        post(c, down: true)
        usleep(useconds_t((step.ms ?? 1000) * 1000))
        post(c, down: false)
    }
}

final class Backdrop {
    let window: NSWindow
    init(screen: NSScreen) {
        window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue - 1)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.ignoresMouseEvents = true
        let view = NSView(frame: screen.frame)
        view.wantsLayer = true
        let gradient = CAGradientLayer()
        gradient.frame = view.bounds
        gradient.colors = [
            NSColor(calibratedRed: 0.20, green: 0.16, blue: 0.42, alpha: 1).cgColor,
            NSColor(calibratedRed: 0.06, green: 0.18, blue: 0.32, alpha: 1).cgColor,
        ]
        gradient.startPoint = CGPoint(x: 0, y: 1)
        gradient.endPoint = CGPoint(x: 1, y: 0)
        view.layer = gradient
        window.contentView = view
        window.orderFrontRegardless()
    }
}

let args = CommandLine.arguments
if args.count == 2 && args[1] == "--probe-tap" {
    let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
    let cb: CGEventTapCallBack = { _, _, e, _ in Unmanaged.passUnretained(e) }
    for (name, loc) in [("session", CGEventTapLocation.cgSessionEventTap), ("hid", .cghidEventTap)] {
        for (oname, opt) in [("default", CGEventTapOptions.defaultTap), ("listenOnly", .listenOnly)] {
            let t = CGEvent.tapCreate(tap: loc, place: .headInsertEventTap, options: opt, eventsOfInterest: mask, callback: cb, userInfo: nil)
            print("tap \(name) \(oname): \(t != nil)")
        }
    }
    print("AX \(AXIsProcessTrusted()) listen \(CGPreflightListenEventAccess()) post \(CGPreflightPostEventAccess())")
    exit(0)
}
guard args.count == 3 else {
    FileHandle.standardError.write("usage: DemoDriver <scenario.json> <out.mov>\n".data(using: .utf8)!)
    exit(2)
}
guard AXIsProcessTrusted() else {
    FileHandle.standardError.write("DemoDriver needs Accessibility: grant-access <DemoDriver.app>\n".data(using: .utf8)!)
    exit(3)
}
let scenario: Scenario
do {
    scenario = try JSONDecoder().decode(Scenario.self, from: Data(contentsOf: URL(fileURLWithPath: args[1])))
} catch {
    FileHandle.standardError.write("bad scenario: \(error)\n".data(using: .utf8)!)
    exit(2)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let screen = NSScreen.main!
let backdrop = Backdrop(screen: screen)

// Park the cursor on the left edge (no Dock, no hot corner), outside the cropped area.
CGWarpMouseCursorPosition(CGPoint(x: screen.frame.minX + 1, y: screen.frame.midY))

// Write the screen geometry next to the movie, so the export knows where the palette is.
let meta = ["width": screen.frame.width, "height": screen.frame.height, "scale": screen.backingScaleFactor]
try? JSONSerialization.data(withJSONObject: meta).write(to: URL(fileURLWithPath: args[2] + ".json"))

DispatchQueue.global().async {
    usleep(600_000) // let the backdrop draw
    let recorder = Process()
    let command = (scenario.recorder ?? ["/usr/sbin/screencapture", "-v", "-x", "-V", "{duration}", "{out}"])
        .map { $0.replacingOccurrences(of: "{out}", with: args[2])
                 .replacingOccurrences(of: "{duration}", with: String(scenario.duration)) }
    recorder.executableURL = URL(fileURLWithPath: command[0])
    recorder.arguments = Array(command.dropFirst())
    do { try recorder.run() } catch {
        FileHandle.standardError.write("screencapture failed: \(error)\n".data(using: .utf8)!)
        exit(4)
    }
    usleep(1_500_000)
    // Park the cursor again: an alert or the user may have moved it.
    CGWarpMouseCursorPosition(CGPoint(x: screen.frame.minX + 1, y: screen.frame.midY))
    for step in scenario.steps { run(step) }
    recorder.waitUntilExit()
    DispatchQueue.main.async {
        backdrop.window.orderOut(nil)
        exit(recorder.terminationStatus == 0 ? 0 : 4)
    }
}
app.run()
