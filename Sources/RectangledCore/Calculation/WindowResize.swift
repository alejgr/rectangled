/// Adapted from Rectangle's directional move and resize calculators.

import CoreGraphics

extension WindowPlacement {
    func directionalMove(_ action: WindowAction, window: CGRect, in screen: CGRect, cycleFraction: CGFloat?) -> CGRect? {
        guard !window.isEmpty, !window.isInfinite else { return nil }
        let fraction = cycleFraction ?? 0.5
        let horizontal = action == .moveLeft || action == .moveRight
        var target = window
        if horizontal {
            if resizeDirectionalMoves { target.size.width = (screen.width * fraction).rounded(.down) }
            target.origin.x = action == .moveRight ? screen.maxX - target.width : screen.minX
            target.size.height = min(screen.height, window.height)
            if centerDirectionalMoves || window.height >= screen.height {
                target.origin.y = screen.minY + ((screen.height - target.height) / 2).rounded()
            }
        } else {
            if resizeDirectionalMoves { target.size.height = (screen.height * fraction).rounded(.down) }
            target.origin.y = action == .moveUp ? screen.maxY - target.height : screen.minY
            target.size.width = min(screen.width, window.width)
            if centerDirectionalMoves || window.width >= screen.width {
                target.origin.x = screen.minX + ((screen.width - target.width) / 2).rounded()
            }
        }
        guard resizeDirectionalMoves else { return target }
        switch action {
        case .moveLeft: return withGaps(target, applying: [.left, .right], shared: .right)
        case .moveRight: return withGaps(target, applying: [.left, .right], shared: .left)
        case .moveUp: return withGaps(target, applying: [.top, .bottom], shared: .bottom)
        default: return withGaps(target, applying: [.top, .bottom], shared: .top)
        }
    }

    func resizedWindow(_ action: WindowAction, window: CGRect, in screen: CGRect) -> CGRect? {
        guard !window.isEmpty, !window.isInfinite else { return nil }
        var target = window
        switch action {
        case .doubleHeightUp: target.size.height *= 2
        case .doubleHeightDown: target.origin.y -= target.height; target.size.height *= 2
        case .doubleWidthRight: target.size.width *= 2
        case .doubleWidthLeft: target.origin.x -= target.width; target.size.width *= 2
        case .halveHeightUp: target.size.height /= 2; target.origin.y += target.height
        case .halveHeightDown: target.size.height /= 2
        case .halveWidthRight: target.size.width /= 2; target.origin.x += target.width
        case .halveWidthLeft: target.size.width /= 2
        default:
            return changedSize(action, window: window, in: screen)
        }
        let adjusted = target.width < window.width || target.height < window.height
            ? checkedMinimum(target, window: window, in: screen)
            : target
        return withGaps(adjusted)
    }

    private func checkedMinimum(_ target: CGRect, window: CGRect, in screen: CGRect) -> CGRect {
        guard target.size.width >= max(1, (screen.width * minimumSizeFraction.width).rounded(.down)),
              target.size.height >= max(1, (screen.height * minimumSizeFraction.height).rounded(.down)) else { return window }
        return target
    }

    private func changedSize(_ action: WindowAction, window: CGRect, in screen: CGRect) -> CGRect? {
        let shrink = action == .smaller || action == .smallerWidth || action == .smallerHeight
        let delta = shrink ? -sizeOffset : sizeOffset
        let tolerance = windowGap > 0 ? windowGap : 5
        let anchors = (left: abs(window.minX - screen.minX) <= tolerance,
                       right: abs(window.maxX - screen.maxX) <= tolerance,
                       bottom: abs(window.minY - screen.minY) <= tolerance,
                       top: abs(window.maxY - screen.maxY) <= tolerance)
        let shrinkFromMaximize = shrink && anchors.left && anchors.right && anchors.bottom && anchors.top
        var target = window

        if action != .largerHeight && action != .smallerHeight {
            let next = changedSpan(origin: window.minX, length: window.width, screenOrigin: screen.minX,
                                   screenLength: screen.width, delta: delta,
                                   fromStart: anchors.left, fromEnd: anchors.right,
                                   curtain: curtainResize && !shrinkFromMaximize)
            target.origin.x = next.origin
            target.size.width = next.length
        }
        if action != .largerWidth && action != .smallerWidth {
            let freeHeight = action == .smallerHeight || (action == .smaller && shrinkMaximizedHeight)
            let next = changedSpan(origin: window.minY, length: window.height, screenOrigin: screen.minY,
                                   screenLength: screen.height, delta: delta,
                                   fromStart: anchors.bottom, fromEnd: anchors.top,
                                   curtain: curtainResize && !shrinkFromMaximize && !freeHeight)
            target.origin.y = next.length >= screen.height ? window.minY : next.origin
            target.size.height = next.length
        }
        return shrink ? checkedMinimum(target, window: window, in: screen) : target
    }

    private func changedSpan(origin: CGFloat, length: CGFloat, screenOrigin: CGFloat, screenLength: CGFloat,
                             delta: CGFloat, fromStart: Bool, fromEnd: Bool,
                             curtain: Bool) -> (origin: CGFloat, length: CGFloat) {
        var start = origin - (delta / 2).rounded(.down)
        var size = length + delta
        if curtain {
            if fromEnd { start = screenOrigin + screenLength - size - windowGap }
            if fromStart { start = screenOrigin + windowGap }
            if fromStart && fromEnd { size = screenLength - 2 * windowGap }
        }
        return (start, min(size, screenLength))
    }
}
