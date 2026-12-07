/// Adapted from Rectangle's WindowHistory and repeated-placement calculators.

import CoreGraphics

public enum SubsequentExecution: String, Sendable {
    case halvesToThirds = "halves-to-thirds"
    case cycleDisplays = "cycle-displays"
    case disabled
    case cycleDisplaysAndThirds = "cycle-displays-and-thirds"
    case repeatOnNextDisplay = "repeat-on-next-display"
    case cycleQuadrants = "cycle-quadrants"
    case oppositeSide = "opposite-side"
}

public struct WindowPlacementBehavior: Sendable {
    public var subsequentExecution: SubsequentExecution
    public var centerHalfCycles: Bool
    public var repeatedMaximizeRestoresPrevious: Bool
    public var screensOrderedByX: Bool
    public var autoMaximizeOnDisplayChange = true
    public var matchPlacementOnDisplayChange = false
    public var halvesPreserveOtherAxisSize = false

    public init(subsequentExecution: SubsequentExecution = .halvesToThirds,
                centerHalfCycles: Bool = false, repeatedMaximizeRestoresPrevious: Bool = false,
                screensOrderedByX: Bool = false) {
        self.subsequentExecution = subsequentExecution
        self.centerHalfCycles = centerHalfCycles
        self.repeatedMaximizeRestoresPrevious = repeatedMaximizeRestoresPrevious
        self.screensOrderedByX = screensOrderedByX
    }
}

/// Keep one history per window. Record a result after the window reports its achieved frame.
public struct WindowPlacementHistory: Sendable {
    fileprivate var lastPlacement: WindowPlacementResult?
    fileprivate var achievedFrame: CGRect?

    public init() {}

    public mutating func record(_ placement: WindowPlacementResult, achievedFrame: CGRect) {
        guard !achievedFrame.isEmpty, !achievedFrame.isInfinite else { return }
        self.lastPlacement = placement
        self.achievedFrame = achievedFrame
    }
}

public struct WindowPlacementResult: Sendable {
    public let frame: CGRect
    public let action: WindowAction
    fileprivate let requestedAction: WindowAction
    fileprivate let restoreFrame: CGRect
    fileprivate let preMaximizeFrame: CGRect?
    fileprivate let fractionStep: Int?
}

public struct PlacementDisplay: Sendable {
    public let frame: CGRect
    public let visibleFrame: CGRect

    public init(frame: CGRect, visibleFrame: CGRect) {
        self.frame = frame
        self.visibleFrame = visibleFrame
    }
}

extension WindowPlacement {
    /// Calculates a placement without modifying the window or its history.
    public func placement(for action: WindowAction, window: CGRect, in visibleFrame: CGRect,
                          history: WindowPlacementHistory = WindowPlacementHistory(),
                          behavior: WindowPlacementBehavior = WindowPlacementBehavior()) -> WindowPlacementResult? {
        placement(for: action, window: window, on: 0,
                  displays: [PlacementDisplay(frame: visibleFrame, visibleFrame: visibleFrame)],
                  history: history, behavior: behavior)
    }

    public func placement(for action: WindowAction, window: CGRect, on displayIndex: Int, displays: [PlacementDisplay],
                          history: WindowPlacementHistory, behavior: WindowPlacementBehavior) -> WindowPlacementResult? {
        guard !window.isEmpty, !window.isInfinite else { return nil }
        guard displays.indices.contains(displayIndex) else { return nil }
        let last = history.achievedFrame == window ? history.lastPlacement : nil
        let restoreFrame = last?.restoreFrame ?? window
        if action == .restore {
            guard let savedFrame = history.lastPlacement?.restoreFrame else { return nil }
            return WindowPlacementResult(frame: savedFrame, action: .restore, requestedAction: action,
                                         restoreFrame: savedFrame, preMaximizeFrame: nil, fractionStep: nil)
        }

        let isMaximize = action == .maximize || action == .almostMaximize
        if isMaximize, behavior.repeatedMaximizeRestoresPrevious, last?.action == action,
           let previousFrame = last?.preMaximizeFrame {
            return WindowPlacementResult(frame: previousFrame, action: .restore, requestedAction: action,
                                         restoreFrame: restoreFrame, preMaximizeFrame: nil, fractionStep: nil)
        }

        if action == .nextDisplay || action == .previousDisplay || action.displayOrdinal != nil {
            guard let target = transferredWindow(action, window: window, from: displayIndex, displays: displays,
                                                 last: last?.action, behavior: behavior) else { return nil }
            return WindowPlacementResult(frame: target.frame, action: target.action, requestedAction: action,
                                         restoreFrame: restoreFrame, preMaximizeFrame: nil, fractionStep: nil)
        }

        let destination = last?.requestedAction == action && last?.action == action
            ? repeatedDisplay(for: action, on: displayIndex, displays: displays, behavior: behavior)
            : nil
        let visibleFrame = displays[destination?.index ?? displayIndex].visibleFrame
        let next = destination.map { (action: $0.action, fractionStep: Optional<Int>.none) }
            ?? nextPlacement(for: action, last: last, visibleFrame: visibleFrame, behavior: behavior)
        let fraction = next.fractionStep.map { Self.cycleFractions[$0] }
        guard var target = frame(for: next.action, window: window, in: visibleFrame, cycleFraction: fraction) else { return nil }
        if destination == nil, behavior.halvesPreserveOtherAxisSize, let last, next.action.oppositeHalf != nil {
            target = Self.preservingOtherAxis(of: window, for: next.action, previous: last.action, target: target)
        }
        return WindowPlacementResult(frame: target, action: next.action, requestedAction: action,
                                     restoreFrame: restoreFrame, preMaximizeFrame: isMaximize ? window : nil,
                                     fractionStep: next.fractionStep)
    }

    private static func preservingOtherAxis(of window: CGRect, for action: WindowAction,
                                            previous: WindowAction, target: CGRect) -> CGRect {
        let corners: [WindowAction] = [.topLeft, .topRight, .bottomLeft, .bottomRight]
        if action == .leftHalf || action == .rightHalf {
            guard previous == .topHalf || previous == .bottomHalf || corners.contains(previous) else { return target }
            return CGRect(x: target.minX, y: window.minY, width: target.width, height: window.height)
        }
        guard previous == .leftHalf || previous == .rightHalf || corners.contains(previous) else { return target }
        return CGRect(x: window.minX, y: target.minY, width: window.width, height: target.height)
    }

    private func transferredWindow(_ action: WindowAction, window: CGRect, from index: Int, displays: [PlacementDisplay],
                                   last: WindowAction?, behavior: WindowPlacementBehavior) -> (frame: CGRect, action: WindowAction)? {
        let order = DisplayLayout.orderedIndices(in: displays.map(\.frame), byX: behavior.screensOrderedByX)
        let destination: Int
        if let position = action.displayOrdinal {
            guard order.indices.contains(position) else { return nil }
            destination = order[position]
        } else {
            guard order.count > 1, let position = order.firstIndex(of: index) else { return nil }
            destination = order[(position + (action == .nextDisplay ? 1 : order.count - 1)) % order.count]
        }
        let source = displays[index].visibleFrame
        let target = displays[destination].visibleFrame
        if let last, behavior.matchPlacementOnDisplayChange, let replay = frame(for: last, window: window, in: target) {
            return (replay, last)
        }
        let transfer = DisplayTransfer.transferredRect(window: window, source: source, destination: target,
                                                        edgeTolerance: 4 + windowGap)
        if transfer.sharedEdges == .all {
            let placement: WindowAction = behavior.autoMaximizeOnDisplayChange ? .maximize : .center
            return frame(for: placement, window: window, in: target).map { ($0, placement) }
        }
        return (transfer.rect, action)
    }

    private func repeatedDisplay(for action: WindowAction, on index: Int, displays: [PlacementDisplay],
                                 behavior: WindowPlacementBehavior) -> (index: Int, action: WindowAction)? {
        guard displays.count > 1 else { return nil }
        let mode = behavior.subsequentExecution
        let frames = displays.map(\.frame)
        if mode == .repeatOnNextDisplay {
            guard ![.larger, .smaller, .largerWidth, .smallerWidth, .largerHeight, .smallerHeight].contains(action) else { return nil }
            let order = DisplayLayout.orderedIndices(in: frames, byX: behavior.screensOrderedByX)
            guard let position = order.firstIndex(of: index) else { return nil }
            return (order[(position + 1) % order.count], action)
        }
        guard mode == .cycleDisplays || mode == .cycleDisplaysAndThirds,
              let opposite = action.oppositeHalf else { return nil }
        let wraps = mode == .cycleDisplays
        if action == .topHalf || action == .bottomHalf {
            return DisplayLayout.verticalNeighbor(of: index, above: action == .topHalf, wrap: wraps, in: frames)
                .map { ($0, opposite) }
        }
        let order = DisplayLayout.orderedIndices(in: frames, byX: behavior.screensOrderedByX)
        guard let position = order.firstIndex(of: index) else { return nil }
        let adjacent = position + (action == .rightHalf ? 1 : -1)
        guard wraps || order.indices.contains(adjacent) else { return nil }
        return (order[(adjacent + order.count) % order.count], opposite)
    }

    private static let cycleFractions: [CGFloat] = [2 / 3, 1 / 3, 0.5]
    private static let quadrantOrder: [WindowAction] = [.topLeft, .topRight, .bottomLeft, .bottomRight]
    private static let cornerThirdOrder: [WindowAction] = [.topLeftThird, .topRightThird, .bottomLeftThird, .bottomRightThird]

    private func nextPlacement(for action: WindowAction, last: WindowPlacementResult?, visibleFrame: CGRect,
                               behavior: WindowPlacementBehavior) -> (action: WindowAction, fractionStep: Int?) {
        guard let last, last.action != .restore else { return (action, nil) }
        let repeatsRequest = last.requestedAction == action
        let mode = behavior.subsequentExecution
        let shouldResize = mode == .halvesToThirds || mode == .cycleQuadrants || mode == .cycleDisplaysAndThirds
        if repeatsRequest, resizeDirectionalMoves, mode != .disabled,
           [.moveLeft, .moveRight, .moveUp, .moveDown].contains(action) {
            return (action, nextFractionStep(after: last))
        }
        if action == .centerHalf, repeatsRequest, shouldResize || behavior.centerHalfCycles {
            return (action, nextFractionStep(after: last))
        }
        guard mode != .disabled else { return (action, nil) }

        if let opposite = action.oppositeHalf, repeatsRequest {
            if mode == .oppositeSide {
                return (last.action == action ? opposite : action, nil)
            }
            if shouldResize, mode != .cycleDisplaysAndThirds || last.action == action {
                return (action, nextFractionStep(after: last))
            }
        }
        if Self.quadrantOrder.contains(action), repeatsRequest {
            if mode == .cycleQuadrants, let index = Self.quadrantOrder.firstIndex(of: last.action) {
                return (Self.quadrantOrder[(index + 1) % Self.quadrantOrder.count], nil)
            }
            if shouldResize {
                return (action, nextFractionStep(after: last))
            }
        }
        if repeatsRequest, Self.cornerThirdOrder.contains(action),
           let index = Self.cornerThirdOrder.firstIndex(of: last.action) {
            return (Self.cornerThirdOrder[(index + 1) % Self.cornerThirdOrder.count], nil)
        }
        if repeatsRequest, let strip = GridWindowPlacement.repeatedAction(for: action, after: last.action, in: visibleFrame) {
            return (strip, nil)
        }
        if let bands = action.repeatedBands, let index = bands.firstIndex(of: last.action),
           repeatsRequest || (index == 0 && action.canContinueBand(from: last.requestedAction)) {
            return (bands[(index + 1) % bands.count], nil)
        }
        return (action, nil)
    }

    private func nextFractionStep(after last: WindowPlacementResult) -> Int {
        ((last.fractionStep ?? -1) + 1) % Self.cycleFractions.count
    }
}

private extension WindowAction {
    var displayOrdinal: Int? {
        Self.specificDisplays.firstIndex(of: self)
    }

    static let specificDisplays: [WindowAction] = [
        .displayOne, .displayTwo, .displayThree, .displayFour, .displayFive,
        .displaySix, .displaySeven, .displayEight, .displayNine
    ]

    var oppositeHalf: WindowAction? {
        switch self {
        case .leftHalf: return .rightHalf
        case .rightHalf: return .leftHalf
        case .topHalf: return .bottomHalf
        case .bottomHalf: return .topHalf
        default: return nil
        }
    }

    var repeatedBands: [WindowAction]? {
        switch self {
        case .firstThird: return [.firstThird, .centerThird, .lastThird]
        case .lastThird: return [.lastThird, .centerThird, .firstThird]
        case .topVerticalThird: return [.topVerticalThird, .middleVerticalThird, .bottomVerticalThird]
        case .bottomVerticalThird: return [.bottomVerticalThird, .middleVerticalThird, .topVerticalThird]
        case .firstTwoThirds: return [.firstTwoThirds, .lastTwoThirds]
        case .lastTwoThirds: return [.lastTwoThirds, .firstTwoThirds]
        case .topVerticalTwoThirds: return [.topVerticalTwoThirds, .bottomVerticalTwoThirds]
        case .bottomVerticalTwoThirds: return [.bottomVerticalTwoThirds, .topVerticalTwoThirds]
        case .firstFourth: return [.firstFourth, .secondFourth, .thirdFourth, .lastFourth]
        case .lastFourth: return [.lastFourth, .thirdFourth, .secondFourth, .firstFourth]
        case .secondFourth: return [.secondFourth, .lastThreeFourths, .centerHalf]
        case .thirdFourth: return [.thirdFourth, .firstThreeFourths, .centerHalf]
        default: return nil
        }
    }

    func canContinueBand(from previous: WindowAction) -> Bool {
        switch self {
        case .firstThird: return previous == .lastThird
        case .lastThird: return previous == .firstThird
        case .topVerticalThird: return previous == .bottomVerticalThird
        case .bottomVerticalThird: return previous == .topVerticalThird
        case .firstFourth: return previous == .lastFourth
        case .lastFourth: return previous == .firstFourth
        case .firstTwoThirds, .lastTwoThirds: return true
        case .topVerticalTwoThirds: return previous == .bottomVerticalTwoThirds
        case .bottomVerticalTwoThirds: return previous == .topVerticalTwoThirds
        default: return false
        }
    }
}
