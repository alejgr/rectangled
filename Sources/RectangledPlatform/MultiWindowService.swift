/// Adapted from Rectangle's MultiWindowManager, GridTiling and StackCycleManager.

import AppKit
import RectangledCore

final class MultiWindowService {
    private struct Snapshot {
        let window: AccessibilityWindow
        let frame: CGRect
    }

    private var gridStates: [CGDirectDisplayID: GridTiling.State<AccessibilityWindow>] = [:]
    private var stack: [AccessibilityWindow] = []
    private let config: Configuration

    init(config: Configuration) {
        self.config = config
    }

    func execute(_ action: WindowAction, focused: AccessibilityWindow, screens: ScreenSnapshot, source: Int) -> Bool {
        let onlyFocusedApp: Bool
        switch action {
        case .cascadeActiveApp, .tileActiveApp: onlyFocusedApp = true
        case .reverseAll, .tileAll, .tileRows, .tileColumns, .cascadeAll, .cycleStackedWindows, .cycleStackedWindowsBackward:
            onlyFocusedApp = false
        default: return false
        }
        let displays = screens.displays.map(\.frame)
        let screen = screens.displays[source].visibleFrame
        guard !screen.isEmpty else { return true }
        let windows = currentWindows(focused: focused, onlyFocusedApp: onlyFocusedApp).filter {
            DisplayLayout.displayIndex(containing: screens.convert($0.frame), in: displays, fallback: nil) == source
        }
        guard !windows.isEmpty else { return true }
        let bounds = screens.convert(screen)
        func apply(_ entry: Snapshot, _ target: CGRect) -> CGRect? {
            entry.window.place(target, alignedIn: bounds, enhancedUI: config.text("behavior.enhanced_ui") ?? "auto",
                               alignment: config.text("behavior.move_fixed_size_to_edge") ?? "edges-and-corners")
        }

        switch action {
        case .cycleStackedWindows, .cycleStackedWindowsBackward:
            cycle(windows, focused: focused, backward: action == .cycleStackedWindowsBackward)
        case .tileRows, .tileColumns:
            gridStates = gridStates.filter { screens.displayIDs.contains($0.key) }
            let displayID = screens.displayIDs[source]
            let direction: GridTiling.Direction = action == .tileRows ? .rows : .columns
            let scale = screens.scales[source]
            let pixels = CGAffineTransform(scaleX: scale, y: scale)
            let limits = GridTiling.Bounds(screen.applying(pixels))
            guard limits.extent(.rows) > 0, limits.extent(.columns) > 0 else { return true }
            let ordered = windows.sorted { lhs, rhs in
                let a = lhs.frame
                let b = rhs.frame
                if direction == .rows { return (a.minY, a.minX) < (b.minY, b.minX) }
                return (a.minX, a.minY) < (b.minX, b.minY)
            }
            let constraints = ordered.map { candidate -> GridTiling.WindowConstraints in
                if candidate.window.canResize {
                    return .init(width: .resizable(minimum: 1, maximum: limits.extent(.columns)),
                                 height: .resizable(minimum: 1, maximum: limits.extent(.rows)))
                }
                return .init(width: .fixed(Int((candidate.frame.width * scale).rounded())),
                             height: .fixed(Int((candidate.frame.height * scale).rounded())))
            }
            let observed = ordered.map { GridTiling.Bounds(screens.convert($0.frame).applying(pixels)).rect }
            gridStates[displayID] = GridTiling.perform(windows: ordered.map(\.window), observedFrames: observed,
                                                             bounds: limits, direction: direction, limit: 3,
                                                             constraints: constraints, previous: gridStates[displayID]) { index, target in
                let frame = screens.convert(target.applying(pixels.inverted()))
                guard let achieved = apply(ordered[index], frame) else { return .null }
                return GridTiling.Bounds(screens.convert(achieved).applying(pixels)).rect
            }
        case .tileAll, .tileActiveApp:
            let columns = Int(CGFloat(windows.count).squareRoot().rounded(.up))
            let rows = (windows.count + columns - 1) / columns
            let size = CGSize(width: bounds.width / CGFloat(columns), height: bounds.height / CGFloat(rows))
            for (index, window) in byDescendingPID(windows).enumerated() {
                let x = bounds.minX + CGFloat(index % columns) * size.width
                let y = bounds.minY + CGFloat(index / columns) * size.height
                _ = apply(window, CGRect(origin: CGPoint(x: x, y: y), size: size))
            }
        case .cascadeAll, .cascadeActiveApp:
            let offsets = CGFloat(max(1, windows.count - 1))
            let delta = min(30, min(bounds.width, bounds.height) / (2 * offsets))
            let order = onlyFocusedApp
                ? windows.filter { $0.window != focused } + windows.filter { $0.window == focused }
                : byDescendingPID(windows)
            let anchor = windows.first { $0.window == focused }?.frame
            let anchorRight = onlyFocusedApp && (anchor?.midX ?? bounds.midX) > bounds.midX
            let anchorBottom = onlyFocusedApp && (anchor?.midY ?? bounds.midY) > bounds.midY
            for (index, window) in order.enumerated() {
                let offset = CGFloat(index) * delta
                let size = onlyFocusedApp ? anchor?.size ?? window.frame.size : window.frame.size
                let reserved = onlyFocusedApp ? delta * CGFloat(order.count - 1) : offset
                let width = min(size.width, bounds.width - reserved)
                let height = min(size.height, bounds.height - reserved)
                let x = anchorRight ? bounds.maxX - width - offset : bounds.minX + offset
                let y = anchorBottom ? bounds.maxY - height - (reserved - offset) : bounds.minY + offset
                if apply(window, CGRect(x: x, y: y, width: width, height: height)) != nil {
                    window.window.raise(activate: false)
                }
            }
        case .reverseAll:
            for window in windows {
                var target = window.frame
                target.origin.x = bounds.maxX - (target.minX - bounds.minX) - target.width
                _ = apply(window, target)
            }
        default: break
        }
        return true
    }

    private func byDescendingPID(_ windows: [Snapshot]) -> [Snapshot] {
        windows.sorted { ($0.window.pid ?? 0) > ($1.window.pid ?? 0) }
    }

    private func cycle(_ windows: [Snapshot], focused: AccessibilityWindow, backward: Bool) {
        guard let anchor = windows.first(where: { $0.window == focused })?.frame else { stack = []; return }
        let tolerance = 4 + (config.number("behavior.cycling_overlap_offset_size") ?? 0)
            * (config.number("behavior.cycling_overlap_max_cascade") ?? 0)
        let group = windows.filter {
            abs($0.frame.minX - anchor.minX) <= tolerance && abs($0.frame.minY - anchor.minY) <= tolerance
        }.map(\.window)
        if Set(stack) != Set(group) { stack = group }
        guard stack.count > 1, let index = stack.firstIndex(of: focused) else { return }
        let offset = backward ? 1 : stack.count - 1
        stack[(index + offset) % stack.count].raise()
    }

    private func currentWindows(focused: AccessibilityWindow, onlyFocusedApp: Bool) -> [Snapshot] {
        let focusPID = focused.pid
        let visible = ScreenSnapshot.visibleWindows().filter { !onlyFocusedApp || $0.pid == focusPID }
        let ignored = Set(config.strings("ignore.apps"))
        var candidates: [pid_t: [Snapshot]] = [:]
        for pid in Set(visible.map(\.pid)) {
            guard let app = NSRunningApplication(processIdentifier: pid),
                  app.activationPolicy == .regular, !(app.bundleIdentifier.map(ignored.contains) ?? false) else { continue }
            candidates[pid] = AccessibilityWindow.windows(for: pid).compactMap { window in
                window.frame.map { Snapshot(window: window, frame: $0) }
            }
        }
        var used: Set<AccessibilityWindow> = []
        return visible.compactMap { record in
            let matches = candidates[record.pid, default: []].filter {
                abs($0.frame.minX - record.frame.minX) <= 1 && abs($0.frame.minY - record.frame.minY) <= 1
                    && abs($0.frame.width - record.frame.width) <= 1 && abs($0.frame.height - record.frame.height) <= 1
            }
            let resolved = matches.first { $0.window == focused } ?? (matches.count == 1 ? matches.first : nil)
            guard let resolved, used.insert(resolved.window).inserted else { return nil }
            return resolved
        }
    }
}
