/// ScreenGeometry.swift
/// Adapted from Rectangle's ScreenDetection.swift and CGExtension.swift.

import CoreGraphics

/// Margins in points, applied to a Dock-corrected visible frame.
public struct ScreenMargins: Sendable {
    public var top: CGFloat
    public var bottom: CGFloat
    public var left: CGFloat
    public var right: CGFloat
    public var topNotch: CGFloat?
    public var mainScreenOnly: Bool

    public init(top: CGFloat = 0, bottom: CGFloat = 0, left: CGFloat = 0, right: CGFloat = 0,
                topNotch: CGFloat? = nil, mainScreenOnly: Bool = false) {
        self.top = top
        self.bottom = bottom
        self.left = left
        self.right = right
        self.topNotch = topNotch
        self.mainScreenOnly = mainScreenOnly
    }

    /// Input and output use a bottom-left origin, with y increasing upward.
    public func inset(_ visibleFrame: CGRect, hasNotch: Bool, isMainScreen: Bool) -> CGRect {
        guard !visibleFrame.isNull, !visibleFrame.isInfinite else { return .null }
        guard !mainScreenOnly || isMainScreen else { return visibleFrame }
        let topMargin = hasNotch ? topNotch ?? top : top
        let width = visibleFrame.width - left - right
        let height = visibleFrame.height - bottom - topMargin
        guard width > 0, height > 0 else { return .null }
        return CGRect(x: visibleFrame.minX + left, y: visibleFrame.minY + bottom,
                      width: width, height: height)
    }
}

public enum ScreenCoordinates {
    /// Converts between Quartz/AX and bottom-left coordinates. The same transform works in both
    /// directions. Use the primary display's top edge for every display, including displays above it.
    public static func flipped(_ rect: CGRect, primaryDisplayTop: CGFloat) -> CGRect {
        guard !rect.isNull, !rect.isInfinite else { return rect }
        return CGRect(x: rect.minX, y: primaryDisplayTop - rect.maxY,
                      width: rect.width, height: rect.height)
    }
}

public enum ScreenGeometry {
    /// Reclaims the menu bar reservation, stopping at the notch and preserving the Dock insets.
    public static func frameIgnoringMenuBar(_ visibleFrame: CGRect, screenFrame: CGRect,
                                            topSafeAreaInset: CGFloat) -> CGRect {
        guard !visibleFrame.isNull, !screenFrame.isNull, !screenFrame.isInfinite else { return visibleFrame }
        let top = screenFrame.maxY - max(0, topSafeAreaInset)
        guard top > visibleFrame.maxY else { return visibleFrame }
        return CGRect(x: visibleFrame.minX, y: visibleFrame.minY,
                      width: visibleFrame.width, height: top - visibleFrame.minY)
    }
}
