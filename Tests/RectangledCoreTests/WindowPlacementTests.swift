/// WindowPlacementTests.swift
/// Adapted from Rectangle's HalfSplitCornerCalculationTests and CenterThirdsRectTests.

import CoreGraphics
import RectangledCore
import Testing

struct WindowPlacementTests {
    private let landscape = CGRect(x: 0, y: 0, width: 1000, height: 800)
    private let window = CGRect(x: 100, y: 120, width: 400, height: 300)

    @Test(arguments: [
        (WindowAction.leftHalf, CGRect(x: 0, y: 0, width: 500, height: 800)),
        (.rightHalf, CGRect(x: 500, y: 0, width: 500, height: 800)),
        (.topHalf, CGRect(x: 0, y: 400, width: 1000, height: 400)),
        (.bottomHalf, CGRect(x: 0, y: 0, width: 1000, height: 400)),
        (.topLeft, CGRect(x: 0, y: 400, width: 500, height: 400)),
        (.topRight, CGRect(x: 500, y: 400, width: 500, height: 400)),
        (.bottomLeft, CGRect(x: 0, y: 0, width: 500, height: 400)),
        (.bottomRight, CGRect(x: 500, y: 0, width: 500, height: 400)),
        (.centerHalf, CGRect(x: 250, y: 0, width: 500, height: 800))
    ])
    func defaultHalvesAndCorners(action: WindowAction, expected: CGRect) {
        #expect(WindowPlacement().frame(for: action, window: window, in: landscape) == expected)
    }

    @Test func cornersUseBothSplitRatios() {
        let placement = WindowPlacement(halfSplit: CGSize(width: 0.75, height: 0.25))
        #expect(placement.frame(for: .topLeft, window: window, in: landscape)
                == CGRect(x: 0, y: 600, width: 750, height: 200))
        #expect(placement.frame(for: .bottomRight, window: window, in: landscape)
                == CGRect(x: 750, y: 0, width: 250, height: 600))
    }

    @Test func horizontalThirdsMeetOnAnOddSizedSecondaryDisplay() throws {
        let screen = CGRect(x: -1001, y: 73, width: 1001, height: 800)
        let placement = WindowPlacement()
        let first = try #require(placement.frame(for: .firstThird, window: window, in: screen))
        let middle = try #require(placement.frame(for: .centerThird, window: window, in: screen))
        let last = try #require(placement.frame(for: .lastThird, window: window, in: screen))
        #expect(first.minX == screen.minX)
        #expect(first.maxX == middle.minX)
        #expect(middle.maxX == last.minX)
        #expect(last.maxX == screen.maxX)
        #expect(middle.width == 335)
    }

    @Test func centeredThirdsUseWholePoints() {
        #expect(WindowPlacement().frame(for: .centerTwoThirds, window: window, in: landscape)
                == CGRect(x: 167, y: 0, width: 666, height: 800))
        #expect(WindowPlacement().frame(for: .middleVerticalThird, window: window, in: landscape)
                == CGRect(x: 0, y: 266, width: 1000, height: 268))
    }

    @Test func portraitUsesTopToBottomBandOrder() {
        let screen = CGRect(x: 200, y: -50, width: 800, height: 1001)
        let placement = WindowPlacement()
        #expect(placement.frame(for: .firstThird, window: window, in: screen)
                == CGRect(x: 200, y: 618, width: 800, height: 333))
        #expect(placement.frame(for: .secondFourth, window: window, in: screen)
                == CGRect(x: 200, y: 451, width: 800, height: 250))
        #expect(placement.frame(for: .centerTwoThirds, window: window, in: screen)
                == CGRect(x: 200, y: 117, width: 800, height: 666))
    }

    @Test func sharedEdgesUseHalfTheWindowGap() throws {
        let placement = WindowPlacement(windowGap: 11)
        let left = try #require(placement.frame(for: .leftHalf, window: window, in: landscape))
        let right = try #require(placement.frame(for: .topRight, window: window, in: landscape))
        #expect(left == CGRect(x: 11, y: 11, width: 483.5, height: 778))
        #expect(right == CGRect(x: 505.5, y: 405.5, width: 483.5, height: 383.5))
        #expect(right.minX - left.maxX == 11)
    }

    @Test func maximizeHeightPreservesHorizontalGeometry() {
        let placement = WindowPlacement(windowGap: 10, applyGapsToMaximize: false)
        #expect(placement.frame(for: .maximize, window: window, in: landscape) == landscape)
        #expect(placement.frame(for: .maximizeHeight, window: window, in: landscape)
                == CGRect(x: 100, y: 10, width: 400, height: 780))
    }

    @Test func centerClampsOnlyTheOversizedAxis() {
        let oversized = CGRect(x: 10, y: 20, width: 300, height: 900)
        #expect(WindowPlacement().frame(for: .center, window: oversized, in: landscape)
                == CGRect(x: 350, y: 0, width: 300, height: 800))
    }

    @Test func centeringWindowsOversizedOnBothAxesAppliesMaximizeGaps() {
        let oversized = CGRect(x: 10, y: 20, width: 1100, height: 900)
        #expect(WindowPlacement(windowGap: 10).frame(for: .center, window: oversized, in: landscape)
                == CGRect(x: 10, y: 10, width: 980, height: 780))
    }

    @Test func almostMaximizeFallsBackPerAxis() {
        let placement = WindowPlacement(almostMaximizeSize: CGSize(width: 0, height: 0.75))
        #expect(placement.frame(for: .almostMaximize, window: window, in: landscape)
                == CGRect(x: 50, y: 100, width: 900, height: 600))
    }

    @Test func emptyPlacementsAndUnportedActionsHaveNoFrame() {
        #expect(WindowPlacement().frame(for: .leftHalf, window: window, in: .null) == nil)
        #expect(WindowPlacement(windowGap: 600).frame(for: .leftHalf, window: window, in: landscape) == nil)
        #expect(WindowPlacement().frame(for: .restore, window: window, in: landscape) == nil)
    }

    @Test func actionNamesUseTOMLSpellings() {
        #expect(WindowAction(rawValue: "next-display") == .nextDisplay)
        #expect(WindowAction(rawValue: "top-left-ninth") == .topLeftNinth)
        #expect(WindowAction(rawValue: "left-todo") == nil)
        #expect(WindowAction.allCases.count == Set(WindowAction.allCases.map(\.rawValue)).count)
    }
}
