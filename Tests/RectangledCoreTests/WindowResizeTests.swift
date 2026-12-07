import CoreGraphics
import RectangledCore
import Testing

struct WindowResizeTests {
    private let screen = CGRect(x: 0, y: 0, width: 2560, height: 1415)
    private let fullHeight = CGRect(x: 1895, y: 0, width: 665, height: 1415)

    @Test func zeroMinimumLetsSmallerPassTheDefaultWidthLimit() {
        var geometry = WindowPlacement()
        #expect(geometry.frame(for: .smaller, window: fullHeight, in: screen) == fullHeight)
        geometry.minimumSizeFraction = .zero
        #expect(geometry.frame(for: .smaller, window: fullHeight, in: screen)
                == CGRect(x: 1925, y: 0, width: 635, height: 1415))
    }

    @Test func shrinkingFullHeightCanBeEnabledIndependently() {
        var geometry = WindowPlacement()
        geometry.minimumSizeFraction = .zero
        geometry.shrinkMaximizedHeight = true
        #expect(geometry.frame(for: .smaller, window: fullHeight, in: screen)
                == CGRect(x: 1925, y: 15, width: 635, height: 1385))
    }

    @Test func directionalMoveCentersOnlyWhenEnabled() {
        var geometry = WindowPlacement()
        let floating = CGRect(x: 140, y: 80, width: 400, height: 300)
        #expect(geometry.frame(for: .moveRight, window: floating, in: screen)
                == CGRect(x: 2160, y: 558, width: 400, height: 300))
        geometry.centerDirectionalMoves = false
        #expect(geometry.frame(for: .moveRight, window: floating, in: screen)
                == CGRect(x: 2160, y: 80, width: 400, height: 300))
    }

    @Test func specifiedDimensionsAcceptPointsAndFractions() {
        var geometry = WindowPlacement()
        geometry.specifiedWidth = 0.5
        geometry.specifiedHeight = 600
        #expect(geometry.frame(for: .specified, window: fullHeight, in: screen)
                == CGRect(x: 640, y: 408, width: 1280, height: 600))
    }

    @Test func doublingLeftKeepsTheOriginalRightEdge() {
        let floating = CGRect(x: 700, y: 600, width: 350, height: 300)
        #expect(WindowPlacement().frame(for: .doubleWidthLeft, window: floating, in: screen)
                == CGRect(x: 350, y: 600, width: 700, height: 300))
    }
}
