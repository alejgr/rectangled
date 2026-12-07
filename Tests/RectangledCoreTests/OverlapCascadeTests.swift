import CoreGraphics
import RectangledCore
import Testing

struct OverlapCascadeTests {
    private let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)
    private let target = CGRect(x: 0, y: 400, width: 500, height: 400)

    @Test func pinnedTopEdgeAllowsHorizontalCascade() {
        let occupied = CGRect(x: 0, y: 350, width: 600, height: 450)
        #expect(OverlapCascade.frame(target, occupied: [occupied], in: screen, offset: 11, limit: 1)
                == target.offsetBy(dx: 11, dy: 0))
    }

    @Test func maximizedWindowsDoNotOffsetSmallerPlacements() {
        #expect(OverlapCascade.frame(target, occupied: [screen], in: screen, offset: 11, limit: 2) == target)
    }
}
