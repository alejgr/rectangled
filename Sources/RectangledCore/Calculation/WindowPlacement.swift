/// WindowPlacement.swift
/// Adapted from Rectangle's WindowCalculation, GapCalculation and placement calculators.

import CoreGraphics
import Darwin

public struct WindowPlacement: Sendable {
    /// The fraction of the display reserved for the left and top halves, respectively.
    public var halfSplit: CGSize
    public var almostMaximizeSize: CGSize
    public var windowGap: CGFloat
    public var applyGapsToMaximize: Bool
    public var applyGapsToMaximizeHeight: Bool
    public var minimumSizeFraction = CGSize(width: 0.25, height: 0.25)
    public var sizeOffset: CGFloat = 30
    public var curtainResize = true
    public var shrinkMaximizedHeight = false
    public var centerDirectionalMoves = true
    public var resizeDirectionalMoves = false
    public var specifiedWidth: CGFloat?
    public var specifiedHeight: CGFloat?

    public init(halfSplit: CGSize = CGSize(width: 0.5, height: 0.5),
                almostMaximizeSize: CGSize = CGSize(width: 0.9, height: 0.9),
                windowGap: CGFloat = 0,
                applyGapsToMaximize: Bool = true, applyGapsToMaximizeHeight: Bool = true) {
        self.halfSplit = halfSplit
        self.almostMaximizeSize = almostMaximizeSize
        self.windowGap = windowGap
        self.applyGapsToMaximize = applyGapsToMaximize
        self.applyGapsToMaximizeHeight = applyGapsToMaximizeHeight
    }

    /// Calculates the initial placement on a single screen in bottom-left coordinates.
    public func frame(for action: WindowAction, window: CGRect, in visibleFrame: CGRect) -> CGRect? {
        frame(for: action, window: window, in: visibleFrame, cycleFraction: nil)
    }

    func frame(for action: WindowAction, window: CGRect, in visibleFrame: CGRect, cycleFraction: CGFloat?) -> CGRect? {
        guard !visibleFrame.isInfinite, !visibleFrame.isEmpty else { return nil }
        let placement: (frame: CGRect, shared: Edges)
        let horizontalBand = visibleFrame.width > visibleFrame.height
        switch action {
        case .leftHalf:
            placement = (split(visibleFrame, edges: .left, cycleFraction: cycleFraction), .right)
        case .rightHalf:
            placement = (split(visibleFrame, edges: .right, cycleFraction: cycleFraction), .left)
        case .topHalf:
            placement = (split(visibleFrame, edges: .top, cycleFraction: cycleFraction), .bottom)
        case .bottomHalf:
            placement = (split(visibleFrame, edges: .bottom, cycleFraction: cycleFraction), .top)
        case .topLeft:
            placement = (split(visibleFrame, edges: [.top, .left], cycleFraction: cycleFraction), [.bottom, .right])
        case .topRight:
            placement = (split(visibleFrame, edges: [.top, .right], cycleFraction: cycleFraction), [.bottom, .left])
        case .bottomLeft:
            placement = (split(visibleFrame, edges: [.bottom, .left], cycleFraction: cycleFraction), [.top, .right])
        case .bottomRight:
            placement = (split(visibleFrame, edges: [.bottom, .right], cycleFraction: cycleFraction), [.top, .left])
        case .topLeftThird, .topRightThird, .bottomLeftThird, .bottomRightThird:
            placement = cornerThird(action, in: visibleFrame)
        case .centerHalf:
            placement = band(.centerHalf, in: visibleFrame, horizontal: horizontalBand,
                             centerHalfFraction: cycleFraction ?? 0.5)
        case .firstThird, .topVerticalThird:
            placement = band(.firstThird, in: visibleFrame, horizontal: action == .firstThird && horizontalBand)
        case .lastThird, .bottomVerticalThird:
            placement = band(.lastThird, in: visibleFrame, horizontal: action == .lastThird && horizontalBand)
        case .centerThird:
            placement = band(.centerThird, in: visibleFrame, horizontal: horizontalBand)
        case .middleVerticalThird:
            // Rectangle's vertical-third action reports horizontal shared gaps.
            placement = (band(.centerThird, in: visibleFrame, horizontal: false).frame, [.left, .right])
        case .firstTwoThirds, .topVerticalTwoThirds:
            placement = band(.firstTwoThirds, in: visibleFrame, horizontal: action == .firstTwoThirds && horizontalBand)
        case .lastTwoThirds, .bottomVerticalTwoThirds:
            placement = band(.lastTwoThirds, in: visibleFrame, horizontal: action == .lastTwoThirds && horizontalBand)
        case .centerTwoThirds:
            placement = band(.centerTwoThirds, in: visibleFrame, horizontal: horizontalBand)
        case .firstFourth:
            placement = band(.firstFourth, in: visibleFrame, horizontal: horizontalBand)
        case .secondFourth:
            placement = band(.secondFourth, in: visibleFrame, horizontal: horizontalBand)
        case .thirdFourth:
            placement = band(.thirdFourth, in: visibleFrame, horizontal: horizontalBand)
        case .lastFourth:
            placement = band(.lastFourth, in: visibleFrame, horizontal: horizontalBand)
        case .firstThreeFourths:
            placement = band(.firstThreeFourths, in: visibleFrame, horizontal: horizontalBand)
        case .lastThreeFourths:
            placement = band(.lastThreeFourths, in: visibleFrame, horizontal: horizontalBand)
        case .centerThreeFourths:
            placement = band(.centerThreeFourths, in: visibleFrame, horizontal: horizontalBand)
        case .maximize:
            return maximized(in: visibleFrame)
        case .maximizeHeight:
            guard !window.isInfinite, !window.isEmpty else { return nil }
            let rect = CGRect(x: window.minX, y: visibleFrame.minY, width: window.width, height: visibleFrame.height)
            return applyGapsToMaximizeHeight ? withGaps(rect, applying: [.top, .bottom]) : rect
        case .almostMaximize:
            let size = CGSize(width: (visibleFrame.width * fraction(almostMaximizeSize.width, fallback: 0.9)).rounded(),
                              height: (visibleFrame.height * fraction(almostMaximizeSize.height, fallback: 0.9)).rounded())
            return centered(size, in: visibleFrame)
        case .center, .centerProminently:
            guard !window.isInfinite, !window.isEmpty else { return nil }
            if window.width > visibleFrame.width, window.height > visibleFrame.height {
                return maximized(in: visibleFrame)
            }
            let size = CGSize(width: min(window.width, visibleFrame.width), height: min(window.height, visibleFrame.height))
            let rise = action == .centerProminently ? (visibleFrame.height - size.height) / 4 : 0
            return centered(size, in: visibleFrame)?.offsetBy(dx: 0, dy: rise)
        case .specified:
            guard specifiedWidth != nil || specifiedHeight != nil else { return nil }
            let width = specifiedWidth.map { $0 <= 1 ? visibleFrame.width * $0 : $0.rounded() } ?? window.width
            let height = specifiedHeight.map { $0 <= 1 ? visibleFrame.height * $0 : $0.rounded() } ?? window.height
            return centered(CGSize(width: min(visibleFrame.width, width), height: height), in: visibleFrame)
        case .moveLeft, .moveRight, .moveUp, .moveDown:
            return directionalMove(action, window: window, in: visibleFrame, cycleFraction: cycleFraction)
        case .larger, .smaller, .largerWidth, .smallerWidth, .largerHeight, .smallerHeight,
             .doubleHeightUp, .doubleHeightDown, .doubleWidthLeft, .doubleWidthRight,
             .halveHeightUp, .halveHeightDown, .halveWidthLeft, .halveWidthRight:
            return resizedWindow(action, window: window, in: visibleFrame)
        default:
            guard let gridPlacement = GridWindowPlacement.frame(for: action, in: visibleFrame) else { return nil }
            placement = gridPlacement
        }
        return withGaps(placement.frame, shared: placement.shared)
    }

    private func cornerThird(_ action: WindowAction, in frame: CGRect) -> (frame: CGRect, shared: Edges) {
        let landscape = frame.width > frame.height
        let top = action == .topLeftThird || action == .topRightThird
        let right = action == .topRightThird || action == .bottomRightThird
        let width = floor(landscape ? frame.width * 2 / 3 : frame.width / 2)
        let height = floor(landscape ? frame.height / 2 : frame.height * 2 / 3)
        let x = right ? frame.minX + frame.width / (landscape ? 3 : 2) : frame.minX
        let y = top ? frame.maxY - height : frame.minY
        return (CGRect(x: x, y: y, width: width, height: height),
                [top ? .bottom : .top, right ? .left : .right])
    }

    private func split(_ frame: CGRect, edges: Edges, cycleFraction: CGFloat?) -> CGRect {
        let horizontal = fraction(halfSplit.width, fallback: 0.5)
        let vertical = fraction(halfSplit.height, fallback: 0.5)
        // The default corner expansion axis is horizontal. Full top and bottom halves cycle height.
        let verticalCycleFraction = edges.intersection([.left, .right]).isEmpty ? cycleFraction : nil
        var result = frame
        if edges.contains(.left) {
            result.size.width = floor(frame.width * (cycleFraction ?? horizontal) + 0.0001)
        } else if edges.contains(.right) {
            result.size.width = floor(frame.width * (cycleFraction ?? (1 - horizontal)) + 0.0001)
            result.origin.x = frame.maxX - result.width
        }
        if edges.contains(.top) {
            result.size.height = floor(frame.height * (verticalCycleFraction ?? vertical) + 0.0001)
            result.origin.y = frame.maxY - result.height
        } else if edges.contains(.bottom) {
            result.size.height = floor(frame.height * (verticalCycleFraction ?? (1 - vertical)) + 0.0001)
        }
        return result
    }

    private func band(_ band: Band, in frame: CGRect, horizontal: Bool,
                      centerHalfFraction: CGFloat = 0.5) -> (frame: CGRect, shared: Edges) {
        let length = horizontal ? frame.width : frame.height
        let startEdge: Edges = horizontal ? .left : .top
        let endEdge: Edges = horizontal ? .right : .bottom
        let third = floor(length / 3)
        let fourth = floor(length / 4)
        let start: CGFloat
        let size: CGFloat
        let shared: Edges
        switch band {
        case .firstThird: (start, size, shared) = (0, third, endEdge)
        case .lastThird: (start, size, shared) = (length - third, third, startEdge)
        case .centerThird: (start, size, shared) = (third, length - 2 * third, [startEdge, endEdge])
        case .firstTwoThirds: (start, size, shared) = (0, floor(length * 2 / 3), endEdge)
        case .lastTwoThirds: (start, size, shared) = (length - floor(length * 2 / 3), floor(length * 2 / 3), startEdge)
        case .centerTwoThirds:
            size = 2 * third
            start = horizontal ? floor((length - size) / 2) : ceil((length - size) / 2)
            shared = [startEdge, endEdge]
        case .firstFourth: (start, size, shared) = (0, fourth, endEdge)
        case .secondFourth: (start, size, shared) = (fourth, fourth, [startEdge, endEdge])
        case .thirdFourth: (start, size, shared) = (fourth * 2, fourth, [startEdge, endEdge])
        case .lastFourth: (start, size, shared) = (length - fourth, fourth, startEdge)
        case .firstThreeFourths: (start, size, shared) = (0, floor(length * 3 / 4), endEdge)
        case .lastThreeFourths: (start, size, shared) = (length - floor(length * 3 / 4), floor(length * 3 / 4), startEdge)
        case .centerThreeFourths:
            size = length / 4 * 3
            start = horizontal ? fourth / 2 : length - size - fourth / 2
            shared = [startEdge, endEdge]
        case .centerHalf:
            size = (length * centerHalfFraction).rounded()
            start = horizontal ? ((length - size) / 2).rounded() : length - size - ((length - size) / 2).rounded()
            shared = [startEdge, endEdge]
        }
        if horizontal {
            return (CGRect(x: frame.minX + start, y: frame.minY, width: size, height: frame.height), shared)
        }
        return (CGRect(x: frame.minX, y: frame.maxY - start - size, width: frame.width, height: size), shared)
    }

    private func centered(_ size: CGSize, in frame: CGRect) -> CGRect? {
        guard size.width > 0, size.height > 0 else { return nil }
        return CGRect(x: frame.minX + ((frame.width - size.width) / 2).rounded(),
                      y: frame.minY + ((frame.height - size.height) / 2).rounded(),
                      width: size.width, height: size.height)
    }

    private func maximized(in frame: CGRect) -> CGRect? {
        applyGapsToMaximize ? withGaps(frame) : frame
    }

    private func fraction(_ value: CGFloat, fallback: CGFloat) -> CGFloat {
        value > 0 && value <= 1 ? value : fallback
    }

    func withGaps(_ frame: CGRect, applying edges: Edges = .all, shared: Edges = []) -> CGRect? {
        let gap = max(windowGap, 0)
        // A shared edge needs half a gap because the tile beside it supplies the other half.
        func inset(_ edge: Edges) -> CGFloat {
            guard edges.contains(edge) else { return 0 }
            return shared.contains(edge) ? gap / 2 : gap
        }
        let left = inset(.left)
        let bottom = inset(.bottom)
        let width = frame.width - left - inset(.right)
        let height = frame.height - bottom - inset(.top)
        guard width > 0, height > 0 else { return nil }
        return CGRect(x: frame.minX + left, y: frame.minY + bottom, width: width, height: height)
    }
}

private enum Band {
    case firstThird, centerThird, lastThird
    case firstTwoThirds, centerTwoThirds, lastTwoThirds
    case firstFourth, secondFourth, thirdFourth, lastFourth
    case firstThreeFourths, centerThreeFourths, lastThreeFourths
    case centerHalf
}

struct Edges: OptionSet {
    let rawValue: UInt8
    static let left = Edges(rawValue: 1 << 0)
    static let right = Edges(rawValue: 1 << 1)
    static let top = Edges(rawValue: 1 << 2)
    static let bottom = Edges(rawValue: 1 << 3)
    static let all: Edges = [.left, .right, .top, .bottom]
}
