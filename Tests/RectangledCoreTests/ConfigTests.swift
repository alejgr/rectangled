import Foundation
import RectangledCore
import Testing

struct ConfigTests {
    private let tests = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

    @Test func checkedInTemplateExactlyMatchesDefaults() throws {
        let file = tests.deletingLastPathComponent().appendingPathComponent("config.example.toml")
        let template = try String(contentsOf: file, encoding: .utf8)
        #expect(template == ConfigSchema.template())
        let parsed = ConfigSchema.parse(template)
        #expect(parsed.diagnostics.isEmpty)
        #expect(parsed.configuration == ConfigSchema.parse(nil).configuration)
    }

    @Test func aPartialFileKeepsUnsetAndZeroDistinct() throws {
        let parsed = try fixture("partial")
        #expect(parsed.diagnostics.isEmpty)
        #expect(parsed.configuration.number("sizes.almost_maximize_width") == 0.8)
        #expect(parsed.configuration.number("sizes.almost_maximize_height") == 0.9)
        #expect(parsed.configuration.number("sizes.specified_width") == 1440)
        #expect(parsed.configuration.number("sizes.specified_height") == nil)
        #expect(parsed.configuration.number("sizes.minimum_window_height") == 0)
        #expect(parsed.configuration.number("gaps.screen_edge_top_notch") == 0)
        #expect(parsed.configuration.shortcuts[.leftHalf] == nil)
    }

    @Test func invalidValuesFallBackIndividuallyAndDuplicateBindingsHaveOneWinner() throws {
        let parsed = try fixture("invalid-values")
        #expect(parsed.configuration.number("sizes.almost_maximize_height") == 0.9)
        #expect(parsed.configuration.number("sizes.minimum_window_width") == 0.25)
        #expect(parsed.configuration.number("sizes.size_offset") == 50)
        #expect(parsed.configuration.shortcuts[.leftHalf] == Shortcut("ctrl+opt+left"))
        #expect(parsed.configuration.shortcuts[.rightHalf] == nil)
        #expect(parsed.configuration.shortcuts[.center] == Shortcut("ctrl+opt+c"))
        #expect(parsed.diagnostics.count == 6)
    }

    @Test func syntaxErrorsFallBackToAllDefaultsAndIncludeLocation() throws {
        let parsed = try fixture("invalid-syntax")
        #expect(parsed.configuration == ConfigSchema.parse(nil).configuration)
        #expect(parsed.diagnostics.first?.contains("line 3, column") == true)
    }

    @Test func presetChangesOnlyAbsentBindings() {
        let parsed = ConfigSchema.parse("""
            [general]
            preset = "spectacle"
            [shortcuts]
            center = ""
            right-half = "ctrl+opt+right"
            """)
        #expect(parsed.diagnostics.isEmpty)
        #expect(parsed.configuration.shortcuts[.leftHalf] == Shortcut("cmd+opt+left"))
        #expect(parsed.configuration.shortcuts[.rightHalf] == Shortcut("ctrl+opt+right"))
        #expect(parsed.configuration.shortcuts[.center] == nil)
    }

    @Test func xdgSymlinkTakesPrecedenceAndAbsenceFallsBack() throws {
        let fs = FileManager.default
        let temp = fs.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fs.removeItem(at: temp) }
        let home = temp.appendingPathComponent("home")
        let xdg = temp.appendingPathComponent("xdg")
        let fallbackFolder = home.appendingPathComponent(".config/rectangled")
        let xdgFolder = xdg.appendingPathComponent("rectangled")
        try fs.createDirectory(at: fallbackFolder, withIntermediateDirectories: true)
        try fs.createDirectory(at: xdgFolder, withIntermediateDirectories: true)
        let saved = temp.appendingPathComponent("dotfile.toml")
        let link = xdgFolder.appendingPathComponent("config.toml")
        try "[gaps]\nwindow = 7".write(to: saved, atomically: true, encoding: .utf8)
        try "[gaps]\nwindow = 3".write(to: fallbackFolder.appendingPathComponent("config.toml"), atomically: true, encoding: .utf8)
        try fs.createSymbolicLink(at: link, withDestinationURL: saved)
        let environment = ["XDG_CONFIG_HOME": xdg.path]
        #expect(ConfigSchema.load(home: home, environment: environment).configuration.number("gaps.window") == 7)
        try fs.removeItem(at: link)
        #expect(ConfigSchema.load(home: home, environment: environment).configuration.number("gaps.window") == 3)
        #expect(ConfigSchema.load(home: temp, environment: environment).diagnostics.isEmpty)
    }

    private func fixture(_ name: String) throws -> ConfigLoadResult {
        let file = tests.appendingPathComponent("Fixtures/\(name).toml")
        return ConfigSchema.parse(try String(contentsOf: file, encoding: .utf8))
    }
}
