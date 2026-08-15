import AppKit

/// Magnetic docking between the player's windows.
///
/// Winamp's windows were real OS windows that snapped to each other and then
/// moved as one. That is done here by tracking the drag ourselves rather than
/// handing it to `performDrag`, which gives no opportunity to adjust the
/// position mid-flight.
@MainActor
final class WindowManager {
    static let shared = WindowManager()

    private(set) var windows: [SkinWindow] = []

    /// How close two edges must come before they stick.
    private let threshold: CGFloat = 10
    /// How close counts as already docked, when deciding what moves together.
    private let contact: CGFloat = 2

    private init() {}

    func register(_ window: SkinWindow) {
        guard !windows.contains(where: { $0 === window }) else { return }
        windows.append(window)
    }

    func unregister(_ window: SkinWindow) {
        windows.removeAll { $0 === window }
    }

    private var visibleWindows: [SkinWindow] {
        windows.filter { $0.isVisible }
    }

    // MARK: - Dragging

    /// Runs a drag to completion. Holding command drags the window out of its
    /// group instead of taking the group with it.
    func drag(_ window: SkinWindow, startingWith event: NSEvent) {
        let detach = event.modifierFlags.contains(.command)
        let group = detach ? [window] : group(containing: window)
        let startFrames = group.map { ($0, $0.frame) }
        let startMouse = NSEvent.mouseLocation

        while let next = NSApp.nextEvent(
            matching: [.leftMouseDragged, .leftMouseUp],
            until: .distantFuture,
            inMode: .eventTracking,
            dequeue: true
        ) {
            if next.type == .leftMouseUp { break }

            let now = NSEvent.mouseLocation
            var delta = CGSize(
                width: now.x - startMouse.x,
                height: now.y - startMouse.y
            )

            // Snap the window under the cursor, then move the whole group by
            // the same corrected delta so the arrangement holds together.
            let dragged = window.frame.offsetBy(dx: delta.width, dy: delta.height)
            let snapped = snap(dragged, excluding: group)
            delta.width += snapped.minX - dragged.minX
            delta.height += snapped.minY - dragged.minY

            for (member, origin) in startFrames {
                member.setFrameOrigin(
                    NSPoint(x: origin.minX + delta.width, y: origin.minY + delta.height)
                )
            }
        }

        savePositions()
    }

    /// Every window transitively touching this one.
    func group(containing window: SkinWindow) -> [SkinWindow] {
        var group: [SkinWindow] = [window]
        var changed = true
        while changed {
            changed = false
            for candidate in visibleWindows where !group.contains(where: { $0 === candidate }) {
                if group.contains(where: { touches($0.frame, candidate.frame) }) {
                    group.append(candidate)
                    changed = true
                }
            }
        }
        return group
    }

    private func touches(_ a: NSRect, _ b: NSRect) -> Bool {
        let horizontallyAligned = a.minX < b.maxX + contact && b.minX < a.maxX + contact
        let verticallyAligned = a.minY < b.maxY + contact && b.minY < a.maxY + contact
        let edgeToEdgeVertically =
            abs(a.minY - b.maxY) <= contact || abs(b.minY - a.maxY) <= contact
        let edgeToEdgeHorizontally =
            abs(a.minX - b.maxX) <= contact || abs(b.minX - a.maxX) <= contact
        return (horizontallyAligned && edgeToEdgeVertically)
            || (verticallyAligned && edgeToEdgeHorizontally)
    }

    // MARK: - Snapping

    /// Nudges a proposed frame onto the nearest edge, of another window or of
    /// the screen, when one is within the threshold.
    func snap(_ proposed: NSRect, excluding group: [SkinWindow]) -> NSRect {
        var frame = proposed
        var bestX: (distance: CGFloat, value: CGFloat)?
        var bestY: (distance: CGFloat, value: CGFloat)?

        func considerX(_ candidate: CGFloat) {
            let distance = abs(candidate - frame.minX)
            guard distance <= threshold else { return }
            if bestX == nil || distance < bestX!.distance { bestX = (distance, candidate) }
        }
        func considerY(_ candidate: CGFloat) {
            let distance = abs(candidate - frame.minY)
            guard distance <= threshold else { return }
            if bestY == nil || distance < bestY!.distance { bestY = (distance, candidate) }
        }

        for other in visibleWindows where !group.contains(where: { $0 === other }) {
            let target = other.frame

            // Edge to edge, vertically: stack above or below.
            if frame.maxX > target.minX - threshold, frame.minX < target.maxX + threshold {
                considerY(target.maxY)
                considerY(target.minY - frame.height)
                // Flush sides while stacked.
                considerX(target.minX)
                considerX(target.maxX - frame.width)
            }
            // Edge to edge, horizontally: sit alongside.
            if frame.maxY > target.minY - threshold, frame.minY < target.maxY + threshold {
                considerX(target.maxX)
                considerX(target.minX - frame.width)
                considerY(target.minY)
                considerY(target.maxY - frame.height)
            }
        }

        if let screen = NSScreen.screens.first(where: { $0.frame.intersects(frame) }) ?? NSScreen.main {
            let visible = screen.visibleFrame
            considerX(visible.minX)
            considerX(visible.maxX - frame.width)
            considerY(visible.minY)
            considerY(visible.maxY - frame.height)
        }

        if let bestX { frame.origin.x = bestX.value }
        if let bestY { frame.origin.y = bestY.value }
        return frame
    }

    // MARK: - Scale

    /// Double-size applies to every window at once, anchored so the group does
    /// not walk across the screen each time it is toggled.
    func setScale(_ scale: CGFloat) {
        let anchor = windows.first?.frame.origin
        for window in windows {
            window.skinScale = scale
        }
        if let anchor, let first = windows.first {
            let shift = CGSize(
                width: anchor.x - first.frame.minX,
                height: anchor.y - first.frame.minY
            )
            for window in windows {
                window.setFrameOrigin(
                    NSPoint(x: window.frame.minX + shift.width, y: window.frame.minY + shift.height)
                )
            }
        }
        savePositions()
    }

    // MARK: - Persistence

    private var defaults: UserDefaults { .standard }

    func savePositions() {
        var stored: [String: [String: Double]] = [:]
        for window in windows {
            stored[window.persistenceKey] = [
                "x": Double(window.frame.minX),
                "y": Double(window.frame.minY),
                "w": Double(window.unscaledContentSize.width),
                "h": Double(window.unscaledContentSize.height),
                "shaded": window.isShaded ? 1 : 0,
                "visible": window.isVisible ? 1 : 0,
                "scale": Double(window.skinScale),
            ]
        }
        defaults.set(stored, forKey: "windows")
    }

    /// Returns whether anything was restored, so first launch can fall back to
    /// a sensible default arrangement.
    @discardableResult
    func restorePosition(of window: SkinWindow) -> Bool {
        guard
            let stored = defaults.dictionary(forKey: "windows") as? [String: [String: Double]],
            let entry = stored[window.persistenceKey],
            let x = entry["x"], let y = entry["y"]
        else { return false }

        if let scale = entry["scale"], scale > 0 { window.skinScale = scale }
        if let w = entry["w"], let h = entry["h"], w > 0, h > 0 {
            window.applyContentSize(CGSize(width: w, height: h))
        }
        window.setFrameOrigin(NSPoint(x: x, y: y))
        if entry["shaded"] == 1 { window.setShaded(true) }
        return true
    }

    func wasVisible(_ key: String) -> Bool {
        guard let stored = defaults.dictionary(forKey: "windows") as? [String: [String: Double]]
        else { return false }
        return stored[key]?["visible"] == 1
    }
}
