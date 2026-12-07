/// Adapted from Rectangle's OverlapOffsetGeometry.

import CoreGraphics

package enum OverlapCascade {
    package static func frame(_ target: CGRect, occupied: [CGRect], in screen: CGRect,
                              offset: CGFloat, limit: Int) -> CGRect {
        guard offset > 0 else { return target }
        let isMaximized = coversScreen(target, in: screen)
        let nearby = occupied.filter { $0.intersects(screen) && (isMaximized || !coversScreen($0, in: screen)) }
        var result = target
        for _ in 0..<max(0, limit) {
            guard nearby.contains(where: {
                abs($0.minX - result.minX) < 4 && abs($0.maxY - result.maxY) < 4
            }) else { break }
            let dx: CGFloat = result.maxX + offset <= screen.maxX ? offset : 0
            let dy: CGFloat = result.maxY + offset <= screen.maxY ? offset : 0
            guard dx != 0 || dy != 0 else { break }
            result = result.offsetBy(dx: dx, dy: dy)
        }
        return result
    }

    private static func coversScreen(_ frame: CGRect, in screen: CGRect) -> Bool {
        frame.width > 0.9 * screen.width && frame.height > 0.9 * screen.height
    }
}
