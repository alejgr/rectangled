import Foundation

public struct Shortcut: Equatable, Hashable, Sendable {
    public struct Modifiers: OptionSet, Hashable, Sendable {
        public let rawValue: UInt8
        public init(rawValue: UInt8) { self.rawValue = rawValue }
        public static let control = Self(rawValue: 1 << 0)
        public static let option = Self(rawValue: 1 << 1)
        public static let command = Self(rawValue: 1 << 2)
        public static let shift = Self(rawValue: 1 << 3)
        public static let function = Self(rawValue: 1 << 4)
    }

    public let keyCode: UInt32
    public let modifiers: Modifiers

    public init?(_ text: String) {
        let parts = text.lowercased().split(separator: "+", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count >= 2, let key = parts.last, let code = Self.keyCodes[key] else { return nil }
        var flags: Modifiers = []
        for part in parts.dropLast() {
            guard let modifier = Self.modifierNames[part], !flags.contains(modifier) else { return nil }
            flags.insert(modifier)
        }
        // Carbon rejects registrations that lack Control or Command on newer macOS versions.
        guard flags.contains(.control) || flags.contains(.command) else { return nil }
        self.keyCode = code
        self.modifiers = flags
    }

    private static let modifierNames: [String: Modifiers] = [
        "ctrl": .control, "opt": .option, "alt": .option, "cmd": .command, "shift": .shift, "fn": .function
    ]

    // macOS virtual key codes as defined by HIToolbox's Events.h.
    private static let keyCodes: [String: UInt32] = [
        "a": 0, "b": 11, "c": 8, "d": 2, "e": 14, "f": 3,
        "g": 5, "h": 4, "i": 34, "j": 38, "k": 40, "l": 37,
        "m": 46, "n": 45, "o": 31, "p": 35, "q": 12, "r": 15,
        "s": 1, "t": 17, "u": 32, "v": 9, "w": 13, "x": 7,
        "y": 16, "z": 6, "0": 29, "1": 18, "2": 19, "3": 20,
        "4": 21, "5": 23, "6": 22, "7": 26, "8": 28, "9": 25,
        "return": 36, "tab": 48, "space": 49, "escape": 53, "home": 115, "end": 119,
        "pageup": 116, "pagedown": 121, "f1": 122, "f2": 120, "f3": 99, "f4": 118,
        "f5": 96, "f6": 97, "f7": 98, "f8": 100, "f9": 101, "f10": 109,
        "f11": 103, "f12": 111, "f13": 105, "f14": 107, "f15": 113, "f16": 106,
        "f17": 64, "f18": 79, "f19": 80, "f20": 90, "left": 123, "right": 124,
        "up": 126, "down": 125, "backspace": 51, "delete": 117, "equal": 24, "minus": 27,
        "comma": 43, "period": 47, "slash": 44, "semicolon": 41, "quote": 39, "grave": 50,
        "backslash": 42, "left-bracket": 33, "right-bracket": 30,
    ]
}
