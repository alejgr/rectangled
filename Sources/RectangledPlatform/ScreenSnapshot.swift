/// Adapted from Rectangle's ScreenDetection and StageUtil.

import AppKit
import RectangledCore

struct ScreenSnapshot {
    let primaryTop: CGFloat
    let displays: [PlacementDisplay]
    let scales: [CGFloat]
    let displayIDs: [CGDirectDisplayID]

    init?(config: Configuration, action: WindowAction) {
        let screens = NSScreen.screens
        guard let primary = screens.first else { return nil }
        primaryTop = primary.frame.maxY
        scales = screens.map(\.backingScaleFactor)
        displayIDs = screens.enumerated().map { index, screen in
            (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
                ?? CGDirectDisplayID(index)
        }
        let margins = config.margins
        let ignoreMenuBar = config.bool("gaps.ignore_menu_bar")
        let stageInset = config.number("sizes.stage_size") ?? 190
        let isCentering = action == .center || action == .centerProminently
        let stageWindows = stageInset > 0 && (!isCentering || config.bool("sizes.always_account_for_stage"))
            ? Self.stageWindows(top: primaryTop) : []
        let dock = stageWindows.isEmpty ? nil : UserDefaults(suiteName: "com.apple.dock")?.string(forKey: "orientation")
        let stageOnLeft = dock != "left" && (dock == "right" || Locale.current.language.characterDirection != .rightToLeft)

        displays = screens.enumerated().map { index, screen in
            let top = screen.safeAreaInsets.top
            var visible = screen.visibleFrame
            if ignoreMenuBar {
                visible = ScreenGeometry.frameIgnoringMenuBar(visible, screenFrame: screen.frame, topSafeAreaInset: top)
            }
            if stageWindows.filter({ screen.frame.contains($0) }).count >= 2 {
                let width = min(visible.width, stageInset < 1 ? visible.width * stageInset : stageInset)
                if stageOnLeft { visible.origin.x += width }
                visible.size.width -= width
            }
            visible = margins.inset(visible, hasNotch: top > 0, isMainScreen: index == 0)
            return PlacementDisplay(frame: screen.frame, visibleFrame: visible)
        }
    }

    func convert(_ frame: CGRect) -> CGRect {
        ScreenCoordinates.flipped(frame, primaryDisplayTop: primaryTop)
    }

    static func visibleWindows() -> [(pid: pid_t, frame: CGRect)] {
        let entries = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                kCGNullWindowID) as? [[String: Any]] ?? []
        return entries.compactMap { entry in
            guard entry[kCGWindowLayer as String] as? Int == 0,
                  let pid = entry[kCGWindowOwnerPID as String] as? pid_t,
                  let bounds = entry[kCGWindowBounds as String] as? [String: Any],
                  let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary) else { return nil }
            return (pid, frame)
        }
    }

    private static func stageWindows(top: CGFloat) -> [CGRect] {
        let defaults = UserDefaults(suiteName: "com.apple.WindowManager")
        guard defaults?.bool(forKey: "GloballyEnabled") == true,
              defaults?.object(forKey: "AutoHide") as? Bool == false,
              let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]]
        else { return [] }
        return windows.compactMap { window in
            guard window[kCGWindowOwnerName as String] as? String == "WindowManager",
                  let bounds = window[kCGWindowBounds as String] as? [String: Any],
                  let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary) else { return nil }
            return ScreenCoordinates.flipped(rect, primaryDisplayTop: top)
        }
    }
}
