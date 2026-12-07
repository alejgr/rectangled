/// GridWindowPlacementTests.swift
/// Adapted from Rectangle's VerticalActionTests and its fixed-grid calculators.

import CoreGraphics
import RectangledCore
import Testing

struct GridWindowPlacementTests {
    private let placement = WindowPlacement()
    private let portrait = CGRect(x: -809, y: 40, width: 809, height: 1002)
    private let landscape = CGRect(x: 70, y: -803, width: 1007, height: 803)

    @Test func verticalSixthsCoverTheEntireLandscapeWidth() throws {
        let actions: [WindowAction] = [.firstVerticalSixth, .secondVerticalSixth, .thirdVerticalSixth,
                                       .fourthVerticalSixth, .fifthVerticalSixth, .lastVerticalSixth]
        let expectedWidths: [CGFloat] = [167, 168, 168, 168, 168, 168]
        var left = landscape.minX
        for (action, width) in zip(actions, expectedWidths) {
            let frame = try #require(placement.frame(for: action, window: .zero, in: landscape))
            #expect(frame == CGRect(x: left, y: landscape.minY, width: width, height: landscape.height))
            left = frame.maxX
        }
        #expect(left == landscape.maxX)
    }

    @Test func verticalEighthsCoverTheEntirePortraitHeight() throws {
        let actions: [WindowAction] = [.firstVerticalEighth, .secondVerticalEighth, .thirdVerticalEighth,
                                       .fourthVerticalEighth, .fifthVerticalEighth, .sixthVerticalEighth,
                                       .seventhVerticalEighth, .lastVerticalEighth]
        let expectedHeights: [CGFloat] = [125, 125, 125, 126, 125, 125, 125, 126]
        var top = portrait.maxY
        for (action, height) in zip(actions, expectedHeights) {
            let frame = try #require(placement.frame(for: action, window: .zero, in: portrait))
            #expect(frame == CGRect(x: portrait.minX, y: top - height, width: portrait.width, height: height))
            top = frame.minY
        }
        #expect(top == portrait.minY)
    }

    @Test func verticalStripsApplyGapsOnTheCorrectAxisAfterRotation() {
        let withGap = WindowPlacement(windowGap: 10)
        #expect(withGap.frame(for: .firstVerticalSixth, window: .zero, in: landscape)
                == CGRect(x: 80, y: -793, width: 152, height: 783))
        #expect(withGap.frame(for: .firstVerticalEighth, window: .zero, in: portrait)
                == CGRect(x: -799, y: 922, width: 789, height: 110))
    }

    @Test func fixedPortraitEighthsAnchorTheTopThreeRowsTogether() throws {
        let screen = CGRect(x: 0, y: 0, width: 800, height: 1002)
        let leftColumn: [WindowAction] = [.topLeftEighth, .topCenterRightEighth, .bottomLeftEighth, .bottomCenterRightEighth]
        let frames = try leftColumn.map { action in
            try #require(placement.frame(for: action, window: .zero, in: screen))
        }
        #expect(frames.map(\.minY) == [752, 502, 252, 0])
        #expect(frames.allSatisfy { $0.minX == 0 && $0.size == CGSize(width: 400, height: 250) })
    }

    @Test func portraitSixthsRetainDifferentRightEdgeAnchors() {
        #expect(placement.frame(for: .topRightSixth, window: .zero, in: portrait)
                == CGRect(x: -405, y: 708, width: 404, height: 334))
        #expect(placement.frame(for: .bottomRightSixth, window: .zero, in: portrait)
                == CGRect(x: -404, y: 40, width: 404, height: 334))
    }

    @Test func landscapeNinthsAnchorTheRightColumnToTheScreenEdge() {
        #expect(placement.frame(for: .middleRightNinth, window: .zero, in: landscape)
                == CGRect(x: 742, y: -536, width: 335, height: 267))
    }

    @Test func landscapeTwelfthsRoundCellWidthBeforePlacingColumns() {
        #expect(placement.frame(for: .middleCenterRightTwelfth, window: .zero, in: landscape)
                == CGRect(x: 572, y: -536, width: 251, height: 267))
        #expect(placement.frame(for: .topRightTwelfth, window: .zero, in: landscape)
                == CGRect(x: 823, y: -267, width: 251, height: 267))
    }

    @Test func portraitTwelfthsUseTheUpstreamPlacementAndGapEdges() {
        #expect(WindowPlacement(windowGap: 10).frame(for: .bottomLeftTwelfth, window: .zero, in: portrait)
                == CGRect(x: -261, y: 302, width: 254, height: 235))
    }

    @Test func sixteenthsAnchorTheirInteriorRowsToOppositeEdges() {
        #expect(placement.frame(for: .upperMiddleCenterRightSixteenth, window: .zero, in: landscape)
                == CGRect(x: 572, y: -400, width: 251, height: 200))
        #expect(placement.frame(for: .lowerMiddleRightSixteenth, window: .zero, in: landscape)
                == CGRect(x: 823, y: -603, width: 251, height: 200))
    }
}
