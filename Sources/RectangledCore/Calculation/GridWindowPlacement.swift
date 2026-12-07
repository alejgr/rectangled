/// GridWindowPlacement.swift
/// Adapted from Rectangle's sixth, eighth, ninth, twelfth, and sixteenth calculators.

import CoreGraphics

enum GridWindowPlacement {
    static func repeatedAction(for action: WindowAction, after lastAction: WindowAction, in frame: CGRect) -> WindowAction? {
        switch action {
        case .firstVerticalSixth, .lastVerticalSixth:
            return nextStrip(in: verticalSixths, forward: action == .firstVerticalSixth, after: lastAction)
        case .firstVerticalEighth, .lastVerticalEighth:
            return nextStrip(in: verticalEighths, forward: action == .firstVerticalEighth, after: lastAction)
        default:
            guard let grid = grids.first(where: { $0.landscape.actions.contains(action) }) else { return nil }
            if grid.landscape.columns == 3 && grid.landscape.actions.count == 6 {
                if action == .topCenterSixth || action == .bottomCenterSixth { return nil }
                let positions = frame.width > frame.height ? grid.landscape.actions : grid.portrait!.actions
                return nextStrip(in: positions, forward: action == .topLeftSixth || action == .bottomLeftSixth, after: lastAction)
            }
            return nextStrip(in: grid.landscape.actions, forward: true, after: lastAction)
        }
    }

    private static func nextStrip(in strips: [WindowAction], forward: Bool, after action: WindowAction) -> WindowAction? {
        guard let index = strips.firstIndex(of: action) else { return nil }
        let offset = forward ? 1 : strips.count - 1
        return strips[(index + offset) % strips.count]
    }

    static func frame(for action: WindowAction, in frame: CGRect) -> (frame: CGRect, shared: Edges)? {
        let isLandscape = frame.width > frame.height
        if let column = verticalSixths.firstIndex(of: action) {
            return strip(column, outOf: verticalSixths.count, in: frame, horizontal: isLandscape)
        }
        if let column = verticalEighths.firstIndex(of: action) {
            return strip(column, outOf: verticalEighths.count, in: frame, horizontal: isLandscape)
        }

        for grid in grids {
            guard let landscapeCell = grid.landscape.cell(for: action) else { continue }
            if !isLandscape, let portrait = grid.portrait, let cell = portrait.cell(for: action) {
                let edges = grid.usesLandscapeGapsInPortrait ? landscapeCell.sharedEdges : cell.sharedEdges
                return (portrait.frame(for: cell, in: frame), edges)
            }
            return (grid.landscape.frame(for: landscapeCell, in: frame), landscapeCell.sharedEdges)
        }
        return nil
    }

    private static func strip(_ index: Int, outOf count: Int, in frame: CGRect,
                              horizontal: Bool) -> (frame: CGRect, shared: Edges) {
        let length = horizontal ? frame.width : frame.height
        // Round the boundaries independently to allocate the remainder across the strips.
        let start = (length * CGFloat(index) / CGFloat(count)).rounded(.down)
        let end = (length * CGFloat(index + 1) / CGFloat(count)).rounded(.down)
        var shared: Edges = []
        if index > 0 { shared.insert(horizontal ? .left : .top) }
        if index < count - 1 { shared.insert(horizontal ? .right : .bottom) }
        if horizontal {
            return (CGRect(x: frame.minX + start, y: frame.minY, width: end - start, height: frame.height), shared)
        }
        return (CGRect(x: frame.minX, y: frame.maxY - end, width: frame.width, height: end - start), shared)
    }

    private static let verticalSixths: [WindowAction] = [
        .firstVerticalSixth, .secondVerticalSixth, .thirdVerticalSixth,
        .fourthVerticalSixth, .fifthVerticalSixth, .lastVerticalSixth
    ]

    private static let verticalEighths: [WindowAction] = [
        .firstVerticalEighth, .secondVerticalEighth, .thirdVerticalEighth, .fourthVerticalEighth,
        .fifthVerticalEighth, .sixthVerticalEighth, .seventhVerticalEighth, .lastVerticalEighth
    ]

    // The action order in each layout is left to right, then top to bottom.
    private static let grids = [
        Grid(
            landscape: Layout(columns: 3, topAnchoredRows: 1, horizontalOrigin: .rightEdge, actions: [
                .topLeftSixth, .topCenterSixth, .topRightSixth,
                .bottomLeftSixth, .bottomCenterSixth, .bottomRightSixth
            ]),
            portrait: Layout(columns: 2, topAnchoredRows: 1, horizontalOrigin: .bottomRightEdge, actions: [
                .topLeftSixth, .topRightSixth,
                .topCenterSixth, .bottomCenterSixth,
                .bottomLeftSixth, .bottomRightSixth
            ])
        ),
        Grid(
            landscape: Layout(columns: 4, topAnchoredRows: 1, actions: [
                .topLeftEighth, .topCenterLeftEighth, .topCenterRightEighth, .topRightEighth,
                .bottomLeftEighth, .bottomCenterLeftEighth, .bottomCenterRightEighth, .bottomRightEighth
            ]),
            portrait: Layout(columns: 2, topAnchoredRows: 3, actions: [
                .topLeftEighth, .topCenterLeftEighth,
                .topCenterRightEighth, .topRightEighth,
                .bottomLeftEighth, .bottomCenterLeftEighth,
                .bottomCenterRightEighth, .bottomRightEighth
            ]),
            usesLandscapeGapsInPortrait: true
        ),
        Grid(
            landscape: Layout(columns: 3, topAnchoredRows: 1, horizontalOrigin: .rightEdge, actions: [
                .topLeftNinth, .topCenterNinth, .topRightNinth,
                .middleLeftNinth, .middleCenterNinth, .middleRightNinth,
                .bottomLeftNinth, .bottomCenterNinth, .bottomRightNinth
            ])
        ),
        Grid(
            landscape: Layout(columns: 4, topAnchoredRows: 1, actions: [
                .topLeftTwelfth, .topCenterLeftTwelfth, .topCenterRightTwelfth, .topRightTwelfth,
                .middleLeftTwelfth, .middleCenterLeftTwelfth, .middleCenterRightTwelfth, .middleRightTwelfth,
                .bottomLeftTwelfth, .bottomCenterLeftTwelfth, .bottomCenterRightTwelfth, .bottomRightTwelfth
            ]),
            portrait: Layout(columns: 3, topAnchoredRows: 3, actions: [
                .topLeftTwelfth, .topCenterLeftTwelfth, .topCenterRightTwelfth,
                .topRightTwelfth, .middleLeftTwelfth, .middleCenterLeftTwelfth,
                .middleCenterRightTwelfth, .middleRightTwelfth, .bottomLeftTwelfth,
                .bottomCenterLeftTwelfth, .bottomCenterRightTwelfth, .bottomRightTwelfth
            ]),
            usesLandscapeGapsInPortrait: true
        ),
        Grid(
            landscape: Layout(columns: 4, topAnchoredRows: 2, actions: [
                .topLeftSixteenth, .topCenterLeftSixteenth, .topCenterRightSixteenth, .topRightSixteenth,
                .upperMiddleLeftSixteenth, .upperMiddleCenterLeftSixteenth, .upperMiddleCenterRightSixteenth, .upperMiddleRightSixteenth,
                .lowerMiddleLeftSixteenth, .lowerMiddleCenterLeftSixteenth, .lowerMiddleCenterRightSixteenth, .lowerMiddleRightSixteenth,
                .bottomLeftSixteenth, .bottomCenterLeftSixteenth, .bottomCenterRightSixteenth, .bottomRightSixteenth
            ])
        )
    ]
}

private struct Grid {
    let landscape: Layout
    var portrait: Layout? = nil
    // These upstream calculators report the same sub-action in either orientation.
    var usesLandscapeGapsInPortrait = false
}

private struct Layout {
    enum HorizontalOrigin {
        case cell
        case rightEdge
        case bottomRightEdge
    }

    let columns: Int
    let topAnchoredRows: Int
    var horizontalOrigin: HorizontalOrigin = .cell
    let actions: [WindowAction]

    func cell(for action: WindowAction) -> Cell? {
        guard let index = actions.firstIndex(of: action) else { return nil }
        return Cell(row: index / columns, column: index % columns, rows: actions.count / columns, columns: columns)
    }

    func frame(for cell: Cell, in frame: CGRect) -> CGRect {
        let width = (frame.width / CGFloat(columns)).rounded(.down)
        let height = (frame.height / CGFloat(cell.rows)).rounded(.down)
        let x: CGFloat
        switch horizontalOrigin {
        case .rightEdge where cell.column == columns - 1,
             .bottomRightEdge where cell.column == columns - 1 && cell.row == cell.rows - 1:
            x = frame.maxX - width
        default:
            x = frame.minX + width * CGFloat(cell.column)
        }
        let y = cell.row < topAnchoredRows
            ? frame.maxY - height * CGFloat(cell.row + 1)
            : frame.minY + height * CGFloat(cell.rows - 1 - cell.row)
        return CGRect(x: x, y: y, width: width, height: height)
    }
}

private struct Cell {
    let row: Int
    let column: Int
    let rows: Int
    let columns: Int

    var sharedEdges: Edges {
        var edges: Edges = []
        if row > 0 { edges.insert(.top) }
        if row < rows - 1 { edges.insert(.bottom) }
        if column > 0 { edges.insert(.left) }
        if column < columns - 1 { edges.insert(.right) }
        return edges
    }
}
