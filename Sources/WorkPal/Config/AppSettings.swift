import Foundation
import Carbon

enum PaletteTriggerMode: String {
    case hotkey
    case doubleSpace
    case doubleRightShift
}

struct AppSettings {
    let hotKeyEnabled: Bool
    let hotKeyModifiers: UInt32
    let hotKeyKeyCode: UInt32

    let paletteTriggerMode: PaletteTriggerMode
    let doubleTapWindow: TimeInterval

    let holdSpaceDuration: TimeInterval
    let ignoreFirstKeysWindow: TimeInterval
    let disableAfterTypingWindow: TimeInterval
    let spaceHoldExcludedAppMatchers: Set<String>
    let enableSpaceHoldDebugLogs: Bool

    init() {
        self = Self.loadFromDisk()
    }

    private init(
        hotKeyEnabled: Bool,
        hotKeyModifiers: UInt32,
        hotKeyKeyCode: UInt32,
        paletteTriggerMode: PaletteTriggerMode,
        doubleTapWindow: TimeInterval,
        holdSpaceDuration: TimeInterval,
        ignoreFirstKeysWindow: TimeInterval,
        disableAfterTypingWindow: TimeInterval,
        spaceHoldExcludedAppMatchers: Set<String>,
        enableSpaceHoldDebugLogs: Bool
    ) {
        self.hotKeyEnabled = hotKeyEnabled
        self.hotKeyModifiers = hotKeyModifiers
        self.hotKeyKeyCode = hotKeyKeyCode
        self.paletteTriggerMode = paletteTriggerMode
        self.doubleTapWindow = doubleTapWindow
        self.holdSpaceDuration = holdSpaceDuration
        self.ignoreFirstKeysWindow = ignoreFirstKeysWindow
        self.disableAfterTypingWindow = disableAfterTypingWindow
        self.spaceHoldExcludedAppMatchers = spaceHoldExcludedAppMatchers
        self.enableSpaceHoldDebugLogs = enableSpaceHoldDebugLogs
    }

    private static func defaults() -> AppSettings {
        AppSettings(
            hotKeyEnabled: true,
            hotKeyModifiers: UInt32(cmdKey | optionKey),
            hotKeyKeyCode: UInt32(kVK_Space),
            paletteTriggerMode: .hotkey,
            doubleTapWindow: 0.5,
            holdSpaceDuration: 0.5,
            ignoreFirstKeysWindow: 0.20,
            disableAfterTypingWindow: 0.0,
            spaceHoldExcludedAppMatchers: [
                "com.raycast",
                "raycast",
                "com.github.wez.wezterm",
                "wezterm"
            ],
            enableSpaceHoldDebugLogs: true
        )
    }

    private static func loadFromDisk(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        fileManager: FileManager = .default
    ) -> AppSettings {
        var settings = defaults()

        guard let paths = try? AppPaths.resolve(environment: environment) else {
            return settings
        }

        let configURL = paths.configDir.appendingPathComponent("config.json", isDirectory: false)
        guard fileManager.fileExists(atPath: configURL.path) else {
            return settings
        }

        do {
            let data = try Data(contentsOf: configURL)
            let decoder = JSONDecoder()
            let config = try decoder.decode(RawConfig.self, from: data)

            if let mode = config.paletteTrigger?.mode.flatMap({ PaletteTriggerMode(rawValue: $0) }) {
                settings = settings.with(paletteTriggerMode: mode)
            }

            if let doubleTapMs = config.paletteTrigger?.doubleTapWindowMs, doubleTapMs > 0 {
                settings = settings.with(doubleTapWindow: TimeInterval(doubleTapMs) / 1000.0)
            }

            if let disableAfterTypingMs = config.paletteTrigger?.disableAfterTypingMs, disableAfterTypingMs >= 0 {
                settings = settings.with(disableAfterTypingWindow: TimeInterval(disableAfterTypingMs) / 1000.0)
            }

            if let hotkey = config.hotkey {
                if let enabled = hotkey.enabled {
                    settings = settings.with(hotKeyEnabled: enabled)
                }
                if let parsedModifiers = parseModifiers(hotkey.modifiers), parsedModifiers != 0 {
                    settings = settings.with(hotKeyModifiers: parsedModifiers)
                }
                if let parsedKeyCode = parseKeyCode(hotkey.key) {
                    settings = settings.with(hotKeyKeyCode: parsedKeyCode)
                }
            }

            Log.info("Loaded config from \(configURL.path)", module: "Config")
            Log.info("  paletteTriggerMode = \(settings.paletteTriggerMode.rawValue)", module: "Config")
            Log.info("  doubleTapWindow = \(settings.doubleTapWindow)s", module: "Config")
            Log.info("  hotKeyEnabled = \(settings.hotKeyEnabled)", module: "Config")
        } catch {
            Log.warn("Failed to parse config file at \(configURL.path): \(error.localizedDescription)", module: "Config")
        }

        Log.info("Final settings: mode=\(settings.paletteTriggerMode.rawValue) enableDoubleRightShift would be: \(settings.paletteTriggerMode == .doubleRightShift)", module: "Config")

        return settings
    }

    private func with(
        hotKeyEnabled: Bool? = nil,
        hotKeyModifiers: UInt32? = nil,
        hotKeyKeyCode: UInt32? = nil,
        paletteTriggerMode: PaletteTriggerMode? = nil,
        doubleTapWindow: TimeInterval? = nil,
        disableAfterTypingWindow: TimeInterval? = nil
    ) -> AppSettings {
        AppSettings(
            hotKeyEnabled: hotKeyEnabled ?? self.hotKeyEnabled,
            hotKeyModifiers: hotKeyModifiers ?? self.hotKeyModifiers,
            hotKeyKeyCode: hotKeyKeyCode ?? self.hotKeyKeyCode,
            paletteTriggerMode: paletteTriggerMode ?? self.paletteTriggerMode,
            doubleTapWindow: doubleTapWindow ?? self.doubleTapWindow,
            holdSpaceDuration: holdSpaceDuration,
            ignoreFirstKeysWindow: ignoreFirstKeysWindow,
            disableAfterTypingWindow: disableAfterTypingWindow ?? self.disableAfterTypingWindow,
            spaceHoldExcludedAppMatchers: spaceHoldExcludedAppMatchers,
            enableSpaceHoldDebugLogs: enableSpaceHoldDebugLogs
        )
    }

    private static func parseModifiers(_ values: [String]?) -> UInt32? {
        guard let values else { return nil }
        var flags: UInt32 = 0

        for value in values {
            switch value.lowercased() {
            case "cmd", "command":
                flags |= UInt32(cmdKey)
            case "alt", "option":
                flags |= UInt32(optionKey)
            case "ctrl", "control":
                flags |= UInt32(controlKey)
            case "shift":
                flags |= UInt32(shiftKey)
            default:
                continue
            }
        }

        return flags
    }

    private static func parseKeyCode(_ value: String?) -> UInt32? {
        guard let value else { return nil }

        switch value.lowercased() {
        case "space":
            return UInt32(kVK_Space)
        case "rightshift", "right_shift", "right-shift":
            return UInt32(kVK_RightShift)
        default:
            return nil
        }
    }
}

private struct RawConfig: Decodable {
    let paletteTrigger: RawPaletteTrigger?
    let hotkey: RawHotKey?
}

private struct RawPaletteTrigger: Decodable {
    let mode: String?
    let doubleTapWindowMs: Double?
    let disableAfterTypingMs: Double?
}

private struct RawHotKey: Decodable {
    let enabled: Bool?
    let modifiers: [String]?
    let key: String?
}
