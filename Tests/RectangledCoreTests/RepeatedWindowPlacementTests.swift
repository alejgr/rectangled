/// Adapted from Rectangle's switch-sides and repeated-maximize tests.

import CoreGraphics
import RectangledCore
import Testing

struct RepeatedWindowPlacementTests {
    private let placement = WindowPlacement()
    private let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
    private let floating = CGRect(x: 100, y: 100, width: 400, height: 300)

    @Test func leftHalfCyclesThroughTwoThirdsOneThirdAndHalf() throws {
        let results = try placements(for: .leftHalf, count: 4)
        #expect(results.map(\.frame.width) == [500, 666, 333, 500])
        #expect(results.allSatisfy { $0.frame.minX == 0 && $0.action == .leftHalf })
    }

    @Test func cornerWidthCyclesAndKeepsItsVerticalSplitAndGaps() throws {
        let geometry = WindowPlacement(halfSplit: CGSize(width: 0.6, height: 0.4), windowGap: 10)
        var history = WindowPlacementHistory()
        let first = try #require(geometry.placement(for: .topRight, window: floating, in: screen, history: history))
        history.record(first, achievedFrame: first.frame)
        let second = try #require(geometry.placement(for: .topRight, window: first.frame, in: screen, history: history))
        #expect(first.frame == CGRect(x: 605, y: 365, width: 385, height: 225))
        #expect(second.frame == CGRect(x: 339, y: 365, width: 651, height: 225))
    }

    @Test(arguments: [
        (WindowAction.leftHalf, WindowAction.rightHalf),
        (.rightHalf, .leftHalf), (.topHalf, .bottomHalf), (.bottomHalf, .topHalf)
    ])
    func oppositeSideReturnsToTheRequestedHalf(action: WindowAction, opposite: WindowAction) throws {
        let behavior = WindowPlacementBehavior(subsequentExecution: .oppositeSide)
        let results = try placements(for: action, count: 3, behavior: behavior)
        #expect(results.map(\.action) == [action, opposite, action])
        #expect(results[0].frame == results[2].frame)
        #expect(results[1].frame == placement.frame(for: opposite, window: floating, in: screen))
    }

    @Test func disabledModeKeepsOrdinaryHalvesAndBandsInPlace() throws {
        let behavior = WindowPlacementBehavior(subsequentExecution: .disabled)
        for action in [WindowAction.topHalf, .firstThird, .firstVerticalSixth] {
            let results = try placements(for: action, count: 2, behavior: behavior)
            #expect(results[0].frame == results[1].frame)
        }
    }

    @Test func quadrantCycleKeepsTheUpstreamOrder() throws {
        let results = try placements(for: .topLeft, count: 5,
                                     behavior: WindowPlacementBehavior(subsequentExecution: .cycleQuadrants))
        #expect(results.map(\.action) == [.topLeft, .topRight, .bottomLeft, .bottomRight, .topLeft])
    }

    @Test func explicitlyEnablingCenterHalfCyclesOverridesDisabledMode() throws {
        let behavior = WindowPlacementBehavior(subsequentExecution: .disabled, centerHalfCycles: true)
        let results = try placements(for: .centerHalf, count: 4, behavior: behavior)
        #expect(results.map(\.frame.width) == [500, 667, 333, 500])
        #expect(results.map(\.frame.minX) == [250, 167, 334, 250])
    }

    @Test func switchingSidesModeStillCyclesTwoThirdsBands() throws {
        let behavior = WindowPlacementBehavior(subsequentExecution: .oppositeSide)
        let results = try placements(for: .firstTwoThirds, count: 3, behavior: behavior)
        #expect(results.map(\.action) == [.firstTwoThirds, .lastTwoThirds, .firstTwoThirds])
    }

    @Test func verticalSixthAndEighthShortcutsStepFromTheirEndpoints() throws {
        let sixths = try placements(for: .lastVerticalSixth, count: 7)
        #expect(sixths.map(\.action) == [.lastVerticalSixth, .fifthVerticalSixth, .fourthVerticalSixth,
                                      .thirdVerticalSixth, .secondVerticalSixth, .firstVerticalSixth, .lastVerticalSixth])
        let eighths = try placements(for: .firstVerticalEighth, count: 3)
        #expect(eighths.map(\.action) == [.firstVerticalEighth, .secondVerticalEighth, .thirdVerticalEighth])
    }

    @Test func recordsTheAchievedFrameInsteadOfTheRequestedFrame() throws {
        var history = WindowPlacementHistory()
        let first = try #require(placement.placement(for: .leftHalf, window: floating, in: screen))
        let constrained = CGRect(x: 0, y: 0, width: 525, height: 600)
        history.record(first, achievedFrame: constrained)
        let repeated = try #require(placement.placement(for: .leftHalf, window: constrained, in: screen, history: history))
        #expect(repeated.frame.width == 666)
        let manuallyMoved = constrained.offsetBy(dx: 10, dy: 0)
        let restarted = try #require(placement.placement(for: .leftHalf, window: manuallyMoved, in: screen, history: history))
        #expect(restarted.frame == first.frame)
    }

    @Test func unrecordedAttemptDoesNotAdvanceTheCycle() throws {
        let history = WindowPlacementHistory()
        let first = try #require(placement.placement(for: .leftHalf, window: floating, in: screen, history: history))
        let retry = try #require(placement.placement(for: .leftHalf, window: floating, in: screen, history: history))
        #expect(first.frame == retry.frame)
    }

    @Test func directRestoreUsesTheWindowFrameBeforeTheFirstPlacement() throws {
        var history = WindowPlacementHistory()
        #expect(placement.placement(for: .restore, window: floating, in: screen, history: history) == nil)
        let half = try record(.leftHalf, from: floating, in: &history)
        let third = try record(.lastThird, from: half.frame, in: &history)
        let restored = try record(.restore, from: third.frame, in: &history)
        #expect(restored.action == .restore)
        #expect(restored.frame == floating)
    }

    @Test func aManualMoveReplacesTheRestoreBaselineAtTheNextPlacement() throws {
        var history = WindowPlacementHistory()
        let half = try record(.leftHalf, from: floating, in: &history)
        let manuallyMoved = half.frame.offsetBy(dx: 20, dy: 0)
        let third = try record(.lastThird, from: manuallyMoved, in: &history)
        #expect(try record(.restore, from: third.frame, in: &history).frame == manuallyMoved)
    }

    @Test(arguments: [WindowAction.maximize, .almostMaximize])
    func repeatedMaximizeRestoresTheFrameImmediatelyBeforeMaximizing(action: WindowAction) throws {
        let behavior = WindowPlacementBehavior(repeatedMaximizeRestoresPrevious: true)
        var history = WindowPlacementHistory()
        let half = try record(.leftHalf, from: floating, in: &history)
        let maximized = try record(action, from: half.frame, in: &history, behavior: behavior)
        let restored = try record(action, from: maximized.frame, in: &history, behavior: behavior)
        #expect(restored.action == .restore)
        #expect(restored.frame == half.frame)
        #expect(try record(action, from: restored.frame, in: &history, behavior: behavior).frame == maximized.frame)
    }

    @Test func movingAMaximizedWindowResetsTheAutomaticRestoreTarget() throws {
        let behavior = WindowPlacementBehavior(repeatedMaximizeRestoresPrevious: true)
        var history = WindowPlacementHistory()
        let maximized = try record(.maximize, from: floating, in: &history, behavior: behavior)
        let moved = maximized.frame.offsetBy(dx: 5, dy: 0)
        let maximizedAgain = try record(.maximize, from: moved, in: &history, behavior: behavior)
        #expect(maximizedAgain.action == .maximize)
        #expect(try record(.maximize, from: maximizedAgain.frame, in: &history, behavior: behavior).frame == moved)
    }

    private func placements(for action: WindowAction, count: Int,
                            behavior: WindowPlacementBehavior = WindowPlacementBehavior()) throws -> [WindowPlacementResult] {
        var history = WindowPlacementHistory()
        var window = floating
        return try (0..<count).map { _ in
            let result = try record(action, from: window, in: &history, behavior: behavior)
            window = result.frame
            return result
        }
    }

    private func record(_ action: WindowAction, from window: CGRect, in history: inout WindowPlacementHistory,
                        behavior: WindowPlacementBehavior = WindowPlacementBehavior()) throws -> WindowPlacementResult {
        let result = try #require(placement.placement(for: action, window: window, in: screen,
                                                      history: history, behavior: behavior))
        history.record(result, achievedFrame: result.frame)
        return result
    }
}
