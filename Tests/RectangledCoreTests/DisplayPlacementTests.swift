import CoreGraphics
import RectangledCore
import Testing

struct DisplayPlacementTests {
    private let placement = WindowPlacement()
    private let window = CGRect(x: 100, y: 180, width: 400, height: 300)
    private let first = CGRect(x: 0, y: 0, width: 1000, height: 800)
    private let right = CGRect(x: 1000, y: 0, width: 1200, height: 800)
    private let above = CGRect(x: 200, y: 800, width: 900, height: 800)

    @Test func horizontalDisplayCyclingLandsOnTheFacingEdge() throws {
        let screens = [first, right].map { PlacementDisplay(frame: $0, visibleFrame: $0) }
        let behavior = WindowPlacementBehavior(subsequentExecution: .cycleDisplays)
        var history = WindowPlacementHistory()
        let initial = try #require(placement.placement(for: .rightHalf, window: window, on: 0,
                                                       displays: screens, history: history, behavior: behavior))
        history.record(initial, achievedFrame: initial.frame)
        let next = try #require(placement.placement(for: .rightHalf, window: initial.frame, on: 0,
                                                    displays: screens, history: history, behavior: behavior))
        #expect(next.action == .leftHalf)
        #expect(next.frame == CGRect(x: 1000, y: 0, width: 600, height: 800))
    }

    @Test func displayAndThirdsModeResizesAtTheEndOfTheLayout() throws {
        let screens = [first, right].map { PlacementDisplay(frame: $0, visibleFrame: $0) }
        let behavior = WindowPlacementBehavior(subsequentExecution: .cycleDisplaysAndThirds)
        var history = WindowPlacementHistory()
        let floating = window.offsetBy(dx: 1000, dy: 0)
        let initial = try #require(placement.placement(for: .rightHalf, window: floating, on: 1,
                                                       displays: screens, history: history, behavior: behavior))
        history.record(initial, achievedFrame: initial.frame)
        let next = try #require(placement.placement(for: .rightHalf, window: initial.frame, on: 1,
                                                    displays: screens, history: history, behavior: behavior))
        #expect(next.action == .rightHalf)
        #expect(next.frame == CGRect(x: 1400, y: 0, width: 800, height: 800))
    }

    @Test func verticalCyclingLooksForOverlappingScreensAbove() throws {
        let screens = [first, right, above].map { PlacementDisplay(frame: $0, visibleFrame: $0) }
        let behavior = WindowPlacementBehavior(subsequentExecution: .cycleDisplays)
        var history = WindowPlacementHistory()
        let initial = try #require(placement.placement(for: .topHalf, window: window, on: 0,
                                                       displays: screens, history: history, behavior: behavior))
        history.record(initial, achievedFrame: initial.frame)
        let next = try #require(placement.placement(for: .topHalf, window: initial.frame, on: 0,
                                                    displays: screens, history: history, behavior: behavior))
        #expect(next.action == .bottomHalf)
        #expect(next.frame == CGRect(x: 200, y: 800, width: 900, height: 400))
    }

    @Test func nextDisplayPreservesEdgeInsetsAndSize() throws {
        let screens = [first, right].map { PlacementDisplay(frame: $0, visibleFrame: $0) }
        let anchored = CGRect(x: 2, y: 180, width: 400, height: 300)
        let moved = try #require(placement.placement(for: .nextDisplay, window: anchored, on: 0, displays: screens,
                                                     history: WindowPlacementHistory(), behavior: WindowPlacementBehavior()))
        #expect(moved.frame == CGRect(x: 1002, y: 180, width: 400, height: 300))
    }

    @Test func repeatOnNextDisplayKeepsThePlacement() throws {
        let screens = [first, right].map { PlacementDisplay(frame: $0, visibleFrame: $0) }
        let behavior = WindowPlacementBehavior(subsequentExecution: .repeatOnNextDisplay)
        var history = WindowPlacementHistory()
        let initial = try #require(placement.placement(for: .topLeft, window: window, on: 0,
                                                       displays: screens, history: history, behavior: behavior))
        history.record(initial, achievedFrame: initial.frame)
        let next = try #require(placement.placement(for: .topLeft, window: initial.frame, on: 0,
                                                    displays: screens, history: history, behavior: behavior))
        #expect(next.action == .topLeft)
        #expect(next.frame == CGRect(x: 1000, y: 400, width: 600, height: 400))
    }
}
