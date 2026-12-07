/// ScreenGeometryTests.swift
/// Adapted from Rectangle's ScreenAndDisplayTests.

import CoreGraphics
import RectangledCore
import Testing

struct ScreenGeometryTests {
    private let visible = CGRect(x: -1200, y: 40, width: 1200, height: 800)

    @Test func unsetNotchMarginFallsBackToTopMargin() {
        let margins = ScreenMargins(top: 30, bottom: 10, left: 5, right: 15)
        let expected = CGRect(x: -1195, y: 50, width: 1180, height: 760)
        #expect(margins.inset(visible, hasNotch: true, isMainScreen: true) == expected)
        #expect(margins.inset(visible, hasNotch: false, isMainScreen: true) == expected)
    }

    @Test func notchOverrideDistinguishesZeroFromUnset() {
        var margins = ScreenMargins(top: 30, topNotch: 0)
        #expect(margins.inset(visible, hasNotch: true, isMainScreen: true) == visible)
        #expect(margins.inset(visible, hasNotch: false, isMainScreen: true).height == 770)
        margins.topNotch = 10
        #expect(margins.inset(visible, hasNotch: true, isMainScreen: true).height == 790)
    }

    @Test func mainScreenOnlyMarginsSkipOtherDisplays() {
        let margins = ScreenMargins(top: 30, topNotch: 10, mainScreenOnly: true)
        #expect(margins.inset(visible, hasNotch: true, isMainScreen: false) == visible)
        #expect(margins.inset(visible, hasNotch: true, isMainScreen: true).height == 790)
    }

    @Test func ignoringMenuBarPreservesDockInsetsAndStopsAtNotch() {
        let screen = CGRect(x: -1512, y: 100, width: 1512, height: 982)
        let belowMenuBar = CGRect(x: -1512, y: 160, width: 1512, height: 858)
        let adjusted = ScreenGeometry.frameIgnoringMenuBar(belowMenuBar, screenFrame: screen, topSafeAreaInset: 32)
        #expect(adjusted == CGRect(x: -1512, y: 160, width: 1512, height: 890))
        #expect(ScreenGeometry.frameIgnoringMenuBar(adjusted, screenFrame: screen, topSafeAreaInset: 32) == adjusted)
    }

    @Test func flipUsesPrimaryDisplayTopEvenOnDisplayAboveIt() {
        let above = CGRect(x: -1200, y: 1000, width: 1200, height: 800)
        let quartz = ScreenCoordinates.flipped(above, primaryDisplayTop: 1000)
        #expect(quartz == CGRect(x: -1200, y: -800, width: 1200, height: 800))
        #expect(ScreenCoordinates.flipped(quartz, primaryDisplayTop: 1000) == above)
    }

    @Test func largestWindowIntersectionChoosesTheDisplay() {
        let frames = [CGRect(x: -1000, y: 0, width: 1000, height: 800),
                      CGRect(x: 0, y: 0, width: 1600, height: 1000)]
        let spanning = CGRect(x: -400, y: 100, width: 500, height: 400)
        let outside = CGRect(x: -400, y: 1200, width: 500, height: 200)
        #expect(DisplayLayout.displayIndex(containing: spanning, in: frames, fallback: 1) == 0)
        #expect(DisplayLayout.displayIndex(containing: outside, in: frames, fallback: 1) == 1)
        #expect(DisplayLayout.displayIndex(containing: outside, in: frames, fallback: 2) == nil)
    }

    @Test func displayOrderingKeepsRowsAndUsesOnlyXWhenEnabled() {
        let lowerLeft = CGRect(x: -400, y: -900, width: 1000, height: 900)
        let upperRight = CGRect(x: 600, y: 0, width: 1000, height: 950)
        let upperLeft = CGRect(x: 0, y: 0, width: 600, height: 800)
        let frames = [lowerLeft, upperRight, upperLeft]
        #expect(DisplayLayout.orderedIndices(in: frames) == [2, 1, 0])
        #expect(DisplayLayout.orderedIndices(in: frames, byX: true) == [0, 2, 1])
    }

    @Test func staggeredDisplaysInTheSameBandSortFromLeftToRight() {
        let lowerRight = CGRect(x: 1800, y: -500, width: 800, height: 600)
        let tallMiddle = CGRect(x: 1000, y: -150, width: 800, height: 700)
        let upperLeft = CGRect(x: 0, y: 300, width: 1000, height: 800)
        #expect(DisplayLayout.orderedIndices(in: [lowerRight, upperLeft, tallMiddle]) == [1, 2, 0])
    }
}
