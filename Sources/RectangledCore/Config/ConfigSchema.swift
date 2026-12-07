import Foundation
import TOMLKit

fileprivate enum ConfigValue: Equatable, Sendable {
    case bool(Bool), integer(Int), number(Double), text(String), strings([String])

    var toml: String {
        switch self {
        case .bool(let value): return String(value)
        case .integer(let value): return String(value)
        case .number(let value): return String(value)
        case .text(let value): return "\"\(value)\""
        case .strings(let values): return "[" + values.map { ConfigValue.text($0).toml }.joined(separator: ", ") + "]"
        }
    }
}

fileprivate enum ConfigType {
    case bool, integer(ClosedRange<Int>), number(ClosedRange<Double>), choice([String]), strings

    var description: String {
        switch self {
        case .bool: return "true or false"
        case .integer(let range): return "integer \(range.lowerBound)–\(range.upperBound)"
        case .number(let range): return "number \(range.lowerBound)–\(range.upperBound)"
        case .choice(let values): return values.map { ConfigValue.text($0).toml }.joined(separator: ", ")
        case .strings: return "array of nonempty bundle IDs"
        }
    }

    func value(from value: any TOMLValueConvertible) -> ConfigValue? {
        switch self {
        case .bool: return value.bool.map(ConfigValue.bool)
        case .integer(let range):
            guard let integer = value.int, range.contains(integer) else { return nil }
            return .integer(integer)
        case .number(let range):
            guard let number = value.double ?? value.int.map(Double.init), range.contains(number) else { return nil }
            return .number(number)
        case .choice(let options):
            guard let text = value.string, options.contains(text) else { return nil }
            return .text(text)
        case .strings:
            guard let array = value.array else { return nil }
            var strings: [String] = []
            for item in array {
                guard let string = item.string, !string.isEmpty else { return nil }
                strings.append(string)
            }
            return .strings(strings)
        }
    }
}

public struct Configuration: Equatable, Sendable {
    fileprivate var values: [String: ConfigValue]
    public fileprivate(set) var shortcuts: [WindowAction: Shortcut]

    public func bool(_ key: String) -> Bool {
        if case .bool(let value) = values[key] { return value }
        return false
    }

    public func number(_ key: String) -> Double? {
        if case .number(let value) = values[key] { return value }
        if case .integer(let value) = values[key] { return Double(value) }
        return nil
    }

    public func text(_ key: String) -> String? {
        if case .text(let value) = values[key] { return value }
        return nil
    }

    public func strings(_ key: String) -> [String] {
        if case .strings(let value) = values[key] { return value }
        return []
    }

    public var placement: WindowPlacement {
        var placement = WindowPlacement(almostMaximizeSize: CGSize(width: number("sizes.almost_maximize_width")!,
                                                  height: number("sizes.almost_maximize_height")!),
                        windowGap: number("gaps.window")!, applyGapsToMaximize: bool("gaps.apply_to_maximize"),
                        applyGapsToMaximizeHeight: bool("gaps.apply_to_maximize_height"))
        placement.minimumSizeFraction = CGSize(width: number("sizes.minimum_window_width")!,
                                               height: number("sizes.minimum_window_height")!)
        placement.sizeOffset = number("sizes.size_offset")!
        placement.curtainResize = bool("sizes.curtain_change_size")
        placement.shrinkMaximizedHeight = bool("sizes.smaller_shrinks_maximized_height")
        placement.centerDirectionalMoves = bool("behavior.centered_directional_move")
        placement.resizeDirectionalMoves = bool("behavior.resize_on_directional_move")
        placement.specifiedWidth = number("sizes.specified_width").map { CGFloat($0) }
        placement.specifiedHeight = number("sizes.specified_height").map { CGFloat($0) }
        return placement
    }

    public var behavior: WindowPlacementBehavior {
        var behavior = WindowPlacementBehavior(subsequentExecution: SubsequentExecution(rawValue: text("behavior.subsequent_execution")!)!,
                                centerHalfCycles: bool("behavior.center_half_cycles"),
                                repeatedMaximizeRestoresPrevious: bool("behavior.repeated_maximize_restores_previous"),
                                screensOrderedByX: bool("behavior.screens_ordered_by_x"))
        behavior.autoMaximizeOnDisplayChange = bool("behavior.auto_maximize_on_display_change")
        behavior.matchPlacementOnDisplayChange = bool("behavior.attempt_match_on_next_prev_display")
        behavior.halvesPreserveOtherAxisSize = bool("behavior.halves_preserve_other_axis_size")
        return behavior
    }

    public var margins: ScreenMargins {
        ScreenMargins(top: number("gaps.screen_edge_top")!, bottom: number("gaps.screen_edge_bottom")!,
                      left: number("gaps.screen_edge_left")!, right: number("gaps.screen_edge_right")!,
                      topNotch: number("gaps.screen_edge_top_notch").map { CGFloat($0) },
                      mainScreenOnly: bool("gaps.screen_edge_main_screen_only"))
    }
}

public struct ConfigLoadResult {
    public let configuration: Configuration
    public let diagnostics: [String]
}

public enum ConfigSchema {
    fileprivate struct Option {
        let key: String
        let type: ConfigType
        let defaultValue: ConfigValue?
        let example: ConfigValue?
        let comment: String

        init(_ key: String, _ type: ConfigType, _ value: ConfigValue?, _ comment: String, example: ConfigValue? = nil) {
            self.key = key
            self.type = type
            self.defaultValue = value
            self.example = example
            self.comment = comment
        }
    }

    private static let points = ConfigType.number(0...10000)
    private static let fraction = ConfigType.number(0...1)
    private static let positiveFraction = ConfigType.number(0.000001...1)
    private static let size = ConfigType.number(0.000001...10000)
    private static let sections: [(String, [Option])] = [
        ("general", [
            Option("preset", .choice(["recommended", "spectacle"]), .text("recommended"), "Default keyboard shortcut preset.")
        ]),
        ("behavior", [
            Option("subsequent_execution", .choice(["halves-to-thirds", "cycle-displays", "disabled",
                "cycle-displays-and-thirds", "repeat-on-next-display", "cycle-quadrants", "opposite-side"]),
                .text("halves-to-thirds"), "How repeating a window placement changes its destination."),
            Option("center_half_cycles", .bool, .bool(false), "Also allow centered halves to cycle outside the normal resize modes."),
            Option("resize_on_directional_move", .bool, .bool(false), "Resize along the axis when moving a window to an edge."),
            Option("halves_preserve_other_axis_size", .bool, .bool(false), "Preserve the other axis when combining half placements."),
            Option("centered_directional_move", .bool, .bool(true), "Center a window along the edge to which it is moved."),
            Option("repeated_maximize_restores_previous", .bool, .bool(false), "Repeat maximize or almost-maximize to restore the prior size."),
            Option("move_cursor", .bool, .bool(false), "Move the pointer to the center of the resulting window."),
            Option("auto_maximize_on_display_change", .bool, .bool(true), "Maximize an already maximized window on the destination display."),
            Option("attempt_match_on_next_prev_display", .bool, .bool(false), "Try to replay the previous placement on the destination display."),
            Option("screens_ordered_by_x", .bool, .bool(false), "Order displays by horizontal center instead of rows."),
            Option("move_fixed_size_to_edge", .choice(["edges-and-corners", "corners", "centered", "leading-corner"]),
                   .text("edges-and-corners"), "Alignment of a window that cannot reach the requested size."),
            Option("cycling_overlap_offset", .bool, .bool(false), "Offset windows landing on an occupied placement."),
            Option("cycling_overlap_offset_size", points, .number(11), "Overlap offset in points per step."),
            Option("cycling_overlap_max_cascade", .integer(0...5), .integer(1), "Maximum overlap offset steps."),
            Option("enhanced_ui", .choice(["auto", "restore", "disable", "disable-always"]), .text("auto"),
                   "Handling of applications' Accessibility Enhanced UI during placement.")
        ]),
        ("sizes", [
            Option("almost_maximize_width", positiveFraction, .number(0.9), "Visible display width fraction for almost-maximize."),
            Option("almost_maximize_height", positiveFraction, .number(0.9), "Visible display height fraction for almost-maximize."),
            Option("minimum_window_width", fraction, .number(0.25), "Minimum width fraction when shrinking. Zero uses the app's minimum."),
            Option("minimum_window_height", fraction, .number(0.25), "Minimum height fraction when shrinking. Zero uses the app's minimum."),
            Option("size_offset", size, .number(30), "Size change in points per press."),
            Option("curtain_change_size", .bool, .bool(true), "Keep a window's anchored screen edges when resizing."),
            Option("smaller_shrinks_maximized_height", .bool, .bool(false), "Allow Smaller to shorten a full-height window."),
            Option("specified_width", size, nil, "Width for specified. Values up to 1 are a fraction, larger values are points.", example: .number(1680)),
            Option("specified_height", size, nil, "Height for specified. Values up to 1 are a fraction, larger values are points.", example: .number(1050)),
            Option("stage_size", points, .number(190), "Stage Manager strip width. Values below 1 are a display fraction."),
            Option("always_account_for_stage", .bool, .bool(false), "Also reserve space for Stage Manager when centering.")
        ]),
        ("gaps", [
            Option("window", points, .number(0), "Gap in points between adjacent placements."),
            Option("screen_edge_top", points, .number(0), "Top screen margin in points."),
            Option("screen_edge_bottom", points, .number(0), "Bottom screen margin in points."),
            Option("screen_edge_left", points, .number(0), "Left screen margin in points."),
            Option("screen_edge_right", points, .number(0), "Right screen margin in points."),
            Option("screen_edge_top_notch", points, nil, "Override the top margin on displays with a notch.", example: .number(5)),
            Option("screen_edge_main_screen_only", .bool, .bool(false), "Apply screen margins only on the primary display."),
            Option("apply_to_maximize", .bool, .bool(true), "Apply window gaps to maximize."),
            Option("apply_to_maximize_height", .bool, .bool(true), "Apply vertical window gaps to maximize-height."),
            Option("ignore_menu_bar", .bool, .bool(false), "Reclaim the menu bar reservation when calculating the visible area.")
        ]),
        ("ignore", [
            Option("apps", .strings, .strings([]), "Disable shortcuts while one of these applications is frontmost.")
        ])
    ]

    private static let recommended: [WindowAction: String] = [
        .leftHalf: "ctrl+opt+left", .rightHalf: "ctrl+opt+right", .topHalf: "ctrl+opt+up", .bottomHalf: "ctrl+opt+down",
        .topLeft: "ctrl+opt+u", .topRight: "ctrl+opt+i", .bottomLeft: "ctrl+opt+j", .bottomRight: "ctrl+opt+k",
        .maximize: "ctrl+opt+return", .maximizeHeight: "ctrl+opt+shift+up", .center: "ctrl+opt+c",
        .restore: "ctrl+opt+backspace", .nextDisplay: "ctrl+opt+cmd+right", .previousDisplay: "ctrl+opt+cmd+left",
        .larger: "ctrl+opt+equal", .smaller: "ctrl+opt+minus", .firstThird: "ctrl+opt+d",
        .firstTwoThirds: "ctrl+opt+e", .centerThird: "ctrl+opt+f", .centerTwoThirds: "ctrl+opt+r",
        .lastTwoThirds: "ctrl+opt+t", .lastThird: "ctrl+opt+g"
    ]

    private static let spectacle: [WindowAction: String] = [
        .leftHalf: "cmd+opt+left", .rightHalf: "cmd+opt+right", .topHalf: "cmd+opt+up", .bottomHalf: "cmd+opt+down",
        .topLeft: "ctrl+cmd+left", .topRight: "ctrl+cmd+right", .bottomLeft: "ctrl+cmd+shift+left",
        .bottomRight: "ctrl+cmd+shift+right", .maximize: "cmd+opt+f", .maximizeHeight: "ctrl+opt+shift+up",
        .center: "cmd+opt+c", .restore: "ctrl+opt+backspace", .nextDisplay: "ctrl+opt+cmd+right",
        .previousDisplay: "ctrl+opt+cmd+left", .larger: "ctrl+opt+shift+right", .smaller: "ctrl+opt+shift+left"
    ]

    public static func template() -> String {
        var lines = [
            "# rectangled configuration. Copy to ~/.config/rectangled/config.toml.",
            "# Read once at startup. Run make restart to apply changes.",
            "# This file contains all defaults for the recommended preset. Comment out shortcut",
            "# assignments to use another preset's defaults, or use an empty string to disable one."
        ]
        for (section, options) in sections {
            lines += ["", "[\(section)]"]
            for option in options {
                let value = option.defaultValue ?? option.example!
                lines += ["# \(option.comment) Allowed: \(option.type.description). Default: \(option.defaultValue?.toml ?? "unset").",
                          "\(option.defaultValue == nil ? "# " : "")\(option.key) = \(value.toml)"]
            }
        }
        lines += ["", "[shortcuts]",
                  "# Each key is a window action. Modifiers: ctrl, opt (alt), cmd, shift, fn.",
                  "# Use Control or Command and a letter, digit, arrow, F-key or named key."]
        for action in WindowAction.allCases {
            let value = ConfigValue.text(recommended[action] ?? "").toml
            lines += ["# \(shortcutDescription(action)) Default: \(value).",
                      "\(action.rawValue) = \(value)"]
        }
        return lines.joined(separator: "\n") + "\n"
    }

    private static func shortcutDescription(_ action: WindowAction) -> String {
        switch action {
        case .restore: return "Restore the focused window to its last manually positioned frame."
        case .nextDisplay: return "Move the focused window to the next display."
        case .previousDisplay: return "Move the focused window to the previous display."
        case .larger, .smaller: return "Make the focused window \(action.rawValue) on both axes."
        case .largerWidth: return "Increase the focused window's width."
        case .smallerWidth: return "Decrease the focused window's width."
        case .largerHeight: return "Increase the focused window's height."
        case .smallerHeight: return "Decrease the focused window's height."
        case .tileAll: return "Tile visible windows on the current display into a grid."
        case .tileActiveApp: return "Tile the frontmost app's windows on the current display."
        case .tileRows: return "Tile visible windows on the current display in rows."
        case .tileColumns: return "Tile visible windows on the current display in columns."
        case .cascadeAll: return "Cascade visible windows on the current display."
        case .cascadeActiveApp: return "Cascade the frontmost app's windows on the current display."
        case .cycleStackedWindows: return "Raise the next window stacked with the focused window."
        case .cycleStackedWindowsBackward: return "Raise the previous window stacked with the focused window."
        case .reverseAll: return "Mirror visible windows horizontally on the current display."
        case .specified: return "Center the focused window using the dimensions in [sizes]."
        case .center: return "Center the focused window."
        case .centerProminently: return "Center the focused window slightly above the vertical midpoint."
        case .maximize: return "Maximize the focused window."
        case .maximizeHeight: return "Maximize the focused window's height."
        case .almostMaximize: return "Center the focused window at the fractions in [sizes]."
        default:
            let words = action.rawValue.replacingOccurrences(of: "-", with: " ")
            if words.hasPrefix("display ") { return "Move the focused window to \(words)." }
            if words.hasPrefix("move ") { return "Move the focused window to the \(words.dropFirst(5)) edge." }
            if words.hasPrefix("double ") || words.hasPrefix("halve ") {
                return "Resize the focused window with \(words)."
            }
            return "Place the focused window in the \(words) of the display."
        }
    }

    public static func parse(_ source: String?) -> ConfigLoadResult {
        do {
            return resolve(try source.map { try TOMLTable(string: $0) })
        } catch let error as TOMLParseError {
            return ConfigLoadResult(configuration: resolve(nil).configuration,
                                    diagnostics: ["TOML parse error at \(error.source.begin): \(error.description)"])
        } catch {
            return ConfigLoadResult(configuration: resolve(nil).configuration,
                                    diagnostics: ["TOML parse error: \(error)"])
        }
    }

    public static func load(home: URL, environment: [String: String]) -> ConfigLoadResult {
        let fallback = home.appendingPathComponent(".config")
        let xdg = environment["XDG_CONFIG_HOME"].flatMap { $0.hasPrefix("/") ? URL(fileURLWithPath: $0) : nil }
        for directory in [xdg, fallback].compactMap({ $0 }) {
            let file = directory.appendingPathComponent("rectangled/config.toml").resolvingSymlinksInPath()
            do {
                return parse(try String(contentsOf: file, encoding: .utf8))
            } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
                continue
            } catch {
                return ConfigLoadResult(configuration: resolve(nil).configuration,
                                        diagnostics: ["Could not read \(file.path): \(error.localizedDescription)"])
            }
        }
        return resolve(nil)
    }

    private static func resolve(_ root: TOMLTable?) -> ConfigLoadResult {
        var values: [String: ConfigValue] = [:]
        var diagnostics: [String] = []
        let knownSections = Set(sections.map(\.0) + ["shortcuts"])
        for key in root?.keys.sorted() ?? [] where !knownSections.contains(key) {
            diagnostics.append("Unknown configuration key: \(key)")
        }
        for (section, options) in sections {
            let table = root?[section]?.table
            if root?[section] != nil, table == nil { diagnostics.append("Expected a table for [\(section)]") }
            let keys = Set(options.map(\.key))
            for key in table?.keys.sorted() ?? [] where !keys.contains(key) {
                diagnostics.append("Unknown configuration key: \(section).\(key)")
            }
            for option in options {
                var value = option.defaultValue
                if let input = table?[option.key] {
                    if let validated = option.type.value(from: input) { value = validated }
                    else { diagnostics.append("Invalid \(section).\(option.key). Expected \(option.type.description)") }
                }
                values[section + "." + option.key] = value
            }
        }

        let preset = values["general.preset"] == .text("spectacle") ? spectacle : recommended
        let overrides = root?["shortcuts"]?.table
        if root?["shortcuts"] != nil, overrides == nil { diagnostics.append("Expected a table for [shortcuts]") }
        for key in overrides?.keys.sorted() ?? [] where WindowAction(rawValue: key) == nil {
            diagnostics.append("Unknown configuration key: shortcuts.\(key)")
        }
        var bindings: [WindowAction: Shortcut] = [:]
        var claimed: [Shortcut: WindowAction] = [:]
        for action in WindowAction.allCases {
            var binding = preset[action].flatMap(Shortcut.init)
            if let input = overrides?[action.rawValue] {
                if input.string == "" { binding = nil }
                else if let parsed = input.string.flatMap(Shortcut.init) { binding = parsed }
                else { diagnostics.append("Invalid shortcut for \(action.rawValue)") }
            }
            guard let binding else { continue }
            if let winner = claimed[binding] {
                diagnostics.append("Duplicate shortcut for \(action.rawValue). Used by \(winner.rawValue)")
            } else {
                claimed[binding] = action
                bindings[action] = binding
            }
        }
        return ConfigLoadResult(configuration: Configuration(values: values, shortcuts: bindings), diagnostics: diagnostics)
    }
}
