import AppKit
import ApplicationServices
import Dispatch
import RectangledCore
import os

final class WindowService {
    private let config: Configuration
    private let placement: WindowPlacement
    private let behavior: WindowPlacementBehavior
    private let ignoredApps: Set<String>
    private let logger: Logger
    private let debug: Bool
    private let multiWindow: MultiWindowService
    private var history: [AccessibilityWindow: WindowPlacementHistory] = [:]
    private var historyOrder: [AccessibilityWindow] = []

    init(config: Configuration, logger: Logger, debug: Bool) {
        self.config = config
        self.placement = config.placement
        self.behavior = config.behavior
        self.ignoredApps = Set(config.strings("ignore.apps"))
        self.logger = logger
        self.debug = debug
        self.multiWindow = MultiWindowService(config: config)
    }

    func execute(_ action: WindowAction) {
        let start = DispatchTime.now()
        guard let window = AccessibilityWindow.focused(), let axFrame = window.frame else { return }
        if !ignoredApps.isEmpty, let id = window.bundleIdentifier, ignoredApps.contains(id) { return }
        guard let screens = ScreenSnapshot(config: config, action: action) else { return }
        let current = screens.convert(axFrame)
        let frames = screens.displays.map(\.frame)
        guard let source = DisplayLayout.displayIndex(containing: current, in: frames, fallback: 0) else { return }
        if multiWindow.execute(action, focused: window, screens: screens, source: source) { return }
        var state = history[window] ?? WindowPlacementHistory()
        guard let target = placement.placement(for: action, window: current, on: source, displays: screens.displays,
                                               history: state, behavior: behavior) else {
            if debug { logger.debug("No placement for \(action.rawValue, privacy: .public)") }
            return
        }
        let destination = DisplayLayout.displayIndex(containing: target.frame, in: frames, fallback: source) ?? source
        let display = screens.convert(screens.displays[destination].visibleFrame)
        let overlay = config.bool("behavior.cycling_overlap_offset") && canOffset(target.action)
            ? offset(target.frame, for: window, current: axFrame,
                     screen: screens.displays[destination].visibleFrame, screens: screens)
            : target.frame
        guard let achieved = window.place(screens.convert(overlay), alignedIn: display,
                                          enhancedUI: config.text("behavior.enhanced_ui") ?? "auto",
                                          alignment: config.text("behavior.move_fixed_size_to_edge") ?? "edges-and-corners") else {
            logger.warning("Accessibility could not apply \(action.rawValue, privacy: .public)")
            return
        }
        state.record(target, achievedFrame: screens.convert(achieved))
        remember(window, state: state)
        if config.bool("behavior.move_cursor") {
            CGWarpMouseCursorPosition(CGPoint(x: achieved.midX, y: achieved.midY))
        }
        if debug {
            let elapsed = Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1_000_000
            logger.debug("\(action.rawValue, privacy: .public) applied in \(elapsed) ms")
        }
    }

    private func canOffset(_ action: WindowAction) -> Bool {
        switch action {
        case .restore, .specified, .almostMaximize, .maximizeHeight, .center, .centerProminently,
             .larger, .smaller, .largerWidth, .smallerWidth, .largerHeight, .smallerHeight,
             .moveLeft, .moveRight, .moveUp, .moveDown, .nextDisplay, .previousDisplay,
             .displayOne, .displayTwo, .displayThree, .displayFour, .displayFive, .displaySix,
             .displaySeven, .displayEight, .displayNine,
             .doubleHeightUp, .doubleHeightDown, .doubleWidthLeft, .doubleWidthRight,
             .halveHeightUp, .halveHeightDown, .halveWidthLeft, .halveWidthRight:
            return false
        default: return true
        }
    }

    private func offset(_ frame: CGRect, for window: AccessibilityWindow, current: CGRect,
                        screen: CGRect, screens: ScreenSnapshot) -> CGRect {
        let step = config.number("behavior.cycling_overlap_offset_size") ?? 0
        let limit = Int(config.number("behavior.cycling_overlap_max_cascade") ?? 0)
        guard step > 0, limit > 0,
              frame.maxX + step <= screen.maxX || frame.maxY + step <= screen.maxY else { return frame }
        var visible = ScreenSnapshot.visibleWindows()
        if let index = visible.firstIndex(where: { $0.pid == window.pid && $0.frame == current }) {
            visible.remove(at: index)
        }
        return OverlapCascade.frame(frame, occupied: visible.map { screens.convert($0.frame) },
                                    in: screen, offset: step, limit: limit)
    }

    private func remember(_ window: AccessibilityWindow, state: WindowPlacementHistory) {
        if let previous = historyOrder.firstIndex(of: window) { historyOrder.remove(at: previous) }
        if historyOrder.count == 128 { history.removeValue(forKey: historyOrder.removeFirst()) }
        historyOrder.append(window)
        history[window] = state
    }
}
