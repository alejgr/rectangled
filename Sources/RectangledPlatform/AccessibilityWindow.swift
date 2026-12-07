/// Adapted from Rectangle's AccessibilityElement and WindowMover.

import AppKit
import ApplicationServices
import RectangledCore

struct AccessibilityWindow: Hashable {
    let element: AXUIElement
    let app: AXUIElement

    static func == (lhs: Self, rhs: Self) -> Bool { CFEqual(lhs.element, rhs.element) }
    func hash(into hasher: inout Hasher) { hasher.combine(CFHash(element)) }

    static func focused() -> Self? {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.25)
        guard let app = elementAttribute(system, kAXFocusedApplicationAttribute) else { return nil }
        AXUIElementSetMessagingTimeout(app, 0.25)
        guard let window = elementAttribute(app, kAXFocusedWindowAttribute),
              attribute(window, kAXSubroleAttribute) as? String != (kAXSystemDialogSubrole as String),
              attribute(window, "AXFullScreen") as? Bool != true else { return nil }
        return Self(element: window, app: app)
    }

    var bundleIdentifier: String? {
        pid.flatMap { NSRunningApplication(processIdentifier: $0)?.bundleIdentifier }
    }

    var pid: pid_t? {
        var pid: pid_t = 0
        guard AXUIElementGetPid(app, &pid) == .success else { return nil }
        return pid
    }

    static func windows(for pid: pid_t) -> [Self] {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.25)
        let windows = attribute(app, kAXWindowsAttribute) as? [AXUIElement] ?? []
        return windows.compactMap { window in
            guard attribute(window, kAXSubroleAttribute) as? String == kAXStandardWindowSubrole,
                  attribute(window, kAXMinimizedAttribute) as? Bool != true,
                  attribute(window, "AXFullScreen") as? Bool != true else { return nil }
            return Self(element: window, app: app)
        }
    }

    var canResize: Bool {
        var settable = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(element, kAXSizeAttribute as CFString, &settable) == .success && settable.boolValue
    }

    func raise(activate: Bool = true) {
        AXUIElementPerformAction(element, kAXRaiseAction as CFString)
        if activate, let pid { NSRunningApplication(processIdentifier: pid)?.activate() }
    }

    var frame: CGRect? {
        guard let pos = Self.attribute(element, kAXPositionAttribute), CFGetTypeID(pos) == AXValueGetTypeID(),
              let size = Self.attribute(element, kAXSizeAttribute), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var origin = CGPoint.zero
        var dimensions = CGSize.zero
        guard AXValueGetValue(pos as! AXValue, .cgPoint, &origin),
              AXValueGetValue(size as! AXValue, .cgSize, &dimensions) else { return nil }
        return CGRect(origin: origin, size: dimensions)
    }

    func place(_ target: CGRect, alignedIn display: CGRect, enhancedUI: String, alignment: String) -> CGRect? {
        let enhancedAttribute = "AXEnhancedUserInterface"
        let wasEnhanced = Self.attribute(app, enhancedAttribute) as? Bool == true
        let temporarilyDisabled = wasEnhanced && Self.disableEnhancedUI(app)
        let chromiumFamilies = ["com.google.Chrome", "org.chromium.Chromium", "com.microsoft.edgemac",
                                "com.brave.Browser", "com.vivaldi.Vivaldi", "com.operasoftware.Opera"]
        let bundleID = enhancedUI == "auto" ? bundleIdentifier : nil
        let chromium = bundleID.map { id in chromiumFamilies.contains { id == $0 || id.hasPrefix($0 + ".") } } ?? false
        let restore = enhancedUI == "restore" || (enhancedUI == "auto" && (!chromium || NSWorkspace.shared.isVoiceOverEnabled))
        defer {
            if temporarilyDisabled, restore {
                AXUIElementSetAttributeValue(app, enhancedAttribute as CFString, kCFBooleanTrue)
            }
        }

        guard let before = frame else { return nil }
        var resized = false
        if target.size != before.size {
            if let value = sizeValue(target.size) {
                resized = AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, value) == .success
            }
        }
        let afterResize = frame ?? before
        let achievedSize = afterResize.size
        let origin = alignedOrigin(target: target, size: achievedSize, display: display, alignment: alignment)
        var moved = origin == afterResize.origin
        if !moved, let value = pointValue(origin) {
            moved = AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, value) == .success
        }
        if moved && !resized && achievedSize != target.size, let value = sizeValue(target.size) {
            // Some apps limit the size at the old position.
            AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, value)
        }
        guard moved || resized else { return nil }
        if let result = frame, result.size != achievedSize,
           let value = pointValue(alignedOrigin(target: target, size: result.size, display: display, alignment: alignment)) {
            AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, value)
        }
        return frame
    }

    private func alignedOrigin(target: CGRect, size: CGSize, display: CGRect, alignment: String) -> CGPoint {
        guard size != target.size else { return target.origin }
        let tolerance: CGFloat = 20
        let left = abs(target.minX - display.minX) <= tolerance
        let right = abs(display.maxX - target.maxX) <= tolerance
        let top = abs(target.minY - display.minY) <= tolerance
        let bottom = abs(display.maxY - target.maxY) <= tolerance
        if alignment == "leading-corner" { return target.origin }
        let anchored = alignment == "edges-and-corners" || (alignment == "corners" && left != right && top != bottom)
        let x = anchored && left != right ? (left ? target.minX : target.maxX - size.width) : target.midX - size.width / 2
        let y = anchored && top != bottom ? (top ? target.minY : target.maxY - size.height) : target.midY - size.height / 2
        return CGPoint(x: x, y: y)
    }

    @discardableResult
    static func disableEnhancedUI(_ app: AXUIElement) -> Bool {
        AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanFalse) == .success
    }

    private static func attribute(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success ? value : nil
    }

    private static func elementAttribute(_ element: AXUIElement, _ key: String) -> AXUIElement? {
        guard let value = attribute(element, key), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private func sizeValue(_ dimensions: CGSize) -> AXValue? {
        var size = dimensions
        return AXValueCreate(.cgSize, &size)
    }

    private func pointValue(_ coordinates: CGPoint) -> AXValue? {
        var point = coordinates
        return AXValueCreate(.cgPoint, &point)
    }
}
