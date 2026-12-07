/// DisplayLayout.swift
/// Adapted from Rectangle's ScreenDetection.swift.

import CoreGraphics

public enum DisplayLayout {
    static func verticalNeighbor(of sourceIndex: Int, above: Bool, wrap: Bool, in frames: [CGRect]) -> Int? {
        let source = frames[sourceIndex]
        let candidates = frames.indices.compactMap { index -> (index: Int, distance: CGFloat, overlap: CGFloat, opposite: Bool)? in
            let frame = frames[index]
            let overlap = min(source.maxX, frame.maxX) - max(source.minX, frame.minX)
            guard index != sourceIndex, overlap > 0 else { return nil }
            let distance = above ? frame.minY - source.maxY : source.minY - frame.maxY
            let opposite = above ? frame.maxY <= source.minY : frame.minY >= source.maxY
            return (index, distance, overlap, opposite)
        }
        func closer(_ lhs: (Int, CGFloat, CGFloat, Bool), _ rhs: (Int, CGFloat, CGFloat, Bool)) -> Bool {
            (lhs.1, -lhs.2) < (rhs.1, -rhs.2)
        }
        return candidates.filter { $0.distance >= 0 }.min(by: closer)?.index
            ?? (wrap ? candidates.filter(\.opposite).min(by: closer)?.index : nil)
    }

    /// Picks the display that contains the largest part of the window, using the supplied fallback
    /// when the window lies outside all displays. Frames share the same coordinate system.
    public static func displayIndex(containing window: CGRect, in frames: [CGRect], fallback: Int?) -> Int? {
        var index = fallback.flatMap { frames.indices.contains($0) ? $0 : nil }
        var largestArea: CGFloat = 0
        for (candidate, frame) in frames.enumerated() {
            let intersection = frame.intersection(window)
            guard !intersection.isEmpty else { continue }
            let area = intersection.width * intersection.height
            if area > largestArea {
                index = candidate
                largestArea = area
            }
        }
        return index
    }

    /// Orders displays by their horizontal center, or by rows from top to bottom and left to right.
    public static func orderedIndices(in frames: [CGRect], byX: Bool = false) -> [Int] {
        if byX {
            return frames.indices.sorted { frames[$0].midX < frames[$1].midX }
        }
        let byTop = frames.indices.sorted { lhs, rhs in
            let left = frames[lhs]
            let right = frames[rhs]
            if left.maxY != right.maxY { return left.maxY > right.maxY }
            if left.minX != right.minX { return left.minX < right.minX }
            return left.minY > right.minY
        }

        // A shorter display can overlap a taller one that also overlaps lower neighbors.
        // Build rows before sorting to keep the order deterministic for these layouts.
        var bands: [[Int]] = []
        var bandMinY = CGFloat.infinity
        for index in byTop {
            let frame = frames[index]
            if frame.maxY > bandMinY {
                bands[bands.count - 1].append(index)
                bandMinY = min(bandMinY, frame.minY)
            } else {
                bands.append([index])
                bandMinY = frame.minY
            }
        }
        return bands.flatMap { band in
            band.sorted { lhs, rhs in
                let left = frames[lhs]
                let right = frames[rhs]
                return left.minX != right.minX ? left.minX < right.minX : left.minY > right.minY
            }
        }
    }
}
