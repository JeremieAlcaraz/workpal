import Foundation
import Carbon

struct AppSettings {
    let hotKeyModifiers: UInt32 = UInt32(cmdKey | optionKey)
    let hotKeyKeyCode: UInt32 = UInt32(kVK_Space)
    let holdSpaceDuration: TimeInterval = 0.5
    let ignoreFirstKeysWindow: TimeInterval = 0.20
    let disableAfterTypingWindow: TimeInterval = 0.0
    let spaceHoldExcludedAppMatchers: Set<String> = [
        "com.raycast",
        "raycast",
        "com.github.wez.wezterm",
        "wezterm"
    ]
    let enableSpaceHoldDebugLogs: Bool = true
}
