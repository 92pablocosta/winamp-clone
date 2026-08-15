import AppKit
import WinampSkin

/// Geometry of the playlist window, in skin pixels.
///
/// The window is built from tiles, which is why it only resizes in whole
/// steps: 25 pixels across, 29 down.
enum PlaylistLayout {
    static let titleHeight = 20
    static let bottomHeight = 38
    static let leftEdge = 12
    static let rightEdge = 20
    static let rowHeight = 12

    static let widthStep = 25
    static let heightStep = 29

    static let topTileWidth = 25
    static let titleBarWidth = 100
    static let cornerWidth = 25
    static let leftTile = CGSize(width: 12, height: 29)
    static let rightTile = CGSize(width: 20, height: 29)
    static let bottomLeftWidth = 125
    static let bottomRightWidth = 150

    /// The five menu buttons along the bottom edge, as offsets from the left
    /// of the window, except `list` which hangs off the right.
    static let menuButtonSize = CGSize(width: 22, height: 18)
    static let menuButtonY = 20  // from the top of the bottom section
    static let menuButtonsX = [11, 40, 69, 98]
    static let listButtonInset = 33

    static func listRect(in size: CGSize) -> CGRect {
        CGRect(
            x: CGFloat(leftEdge),
            y: CGFloat(titleHeight),
            width: size.width - CGFloat(leftEdge + rightEdge),
            height: size.height - CGFloat(titleHeight + bottomHeight)
        )
    }

    static func visibleRows(in size: CGSize) -> Int {
        max(1, Int(listRect(in: size).height) / rowHeight)
    }
}

/// The playlist window's view.
final class PlaylistView: SpriteView {
    enum Menu: Equatable {
        case add, remove, select, misc, list
    }

    var tracks: [Track] = [] { didSet { needsDisplay = true } }
    var currentIndex: Int? { didSet { needsDisplay = true } }
    var selection: Set<Int> = [] { didSet { needsDisplay = true } }
    var scrollOffset = 0 { didSet { needsDisplay = true } }

    var onMenu: ((Menu, CGPoint) -> Void)?
    /// The selected rows should move so they land at this index.
    var onMoveTracks: ((Set<Int>, Int) -> Void)?
    var onPlayTrack: ((Int) -> Void)?
    var onClose: (() -> Void)?
    var onResize: ((CGSize) -> Void)?

    private var pressedMenu: Menu?
    private var dragSource: Int?
    private var dropTarget: Int?
    private var isResizing = false
    private var resizeAnchor = CGPoint.zero
    private var resizeStartSize = CGSize.zero

    private var contentSize: CGSize {
        CGSize(width: bounds.width / scale, height: bounds.height / scale)
    }

    // MARK: - Drawing

    private var isShaded: Bool { (window as? SkinWindow)?.isShaded ?? false }

    override func draw(_ dirtyRect: NSRect) {
        if isShaded {
            drawShaded()
            return
        }
        drawFrame()
        drawTracks()
        drawDropIndicator()
        drawStatus()
    }

    /// Windowshade: a left cap, a tiled middle, and a right cap carrying the
    /// buttons.
    private func drawShaded() {
        let width = Int(contentSize.width)
        let focused = window?.isKeyWindow ?? false
        draw(.playlistShadeBackgroundLeft, at: 0, 0)
        var x = 25
        while x < width - 50 {
            draw(.playlistShadeBackground, at: x, 0)
            x += 25
        }
        draw(
            focused ? .playlistShadeBackgroundRightSelected : .playlistShadeBackgroundRight,
            at: width - 50, 0
        )
    }

    private func drawFrame() {
        let size = contentSize
        let width = Int(size.width)
        let height = Int(size.height)
        let focused = window?.isKeyWindow ?? false

        // Title row: corners, a centred title plate, tiles filling the rest.
        var x = PlaylistLayout.cornerWidth
        while x < width - PlaylistLayout.cornerWidth {
            draw(focused ? .playlistTopTileSelected : .playlistTopTile, at: x, 0)
            x += PlaylistLayout.topTileWidth
        }
        draw(focused ? .playlistTopLeftSelected : .playlistTopLeftCorner, at: 0, 0)
        draw(
            focused ? .playlistTopRightCornerSelected : .playlistTopRightCorner,
            at: width - PlaylistLayout.cornerWidth, 0
        )
        draw(
            focused ? .playlistTitleBarSelected : .playlistTitleBar,
            at: (width - PlaylistLayout.titleBarWidth) / 2, 0
        )

        // Side tiles.
        var y = PlaylistLayout.titleHeight
        while y < height - PlaylistLayout.bottomHeight {
            draw(.playlistLeftTile, at: 0, y)
            draw(.playlistRightTile, at: width - PlaylistLayout.rightEdge, y)
            y += Int(PlaylistLayout.leftTile.height)
        }

        // Bottom row.
        let bottomY = height - PlaylistLayout.bottomHeight
        var bottomX = PlaylistLayout.bottomLeftWidth
        while bottomX < width - PlaylistLayout.bottomRightWidth {
            draw(.playlistBottomTile, at: bottomX, bottomY)
            bottomX += PlaylistLayout.topTileWidth
        }
        draw(.playlistBottomLeftCorner, at: 0, bottomY)
        draw(.playlistBottomRightCorner, at: width - PlaylistLayout.bottomRightWidth, bottomY)
    }

    private func drawTracks() {
        let size = contentSize
        let list = PlaylistLayout.listRect(in: size)
        let colors = skin.pleditColors
        let font = playlistFont(size: 9)

        fill(list, with: NSColor(colors.normalBackground))

        let rows = PlaylistLayout.visibleRows(in: size)
        let durationWidth = 40
        let numberWidth = 22

        for row in 0..<rows {
            let index = scrollOffset + row
            guard tracks.indices.contains(index) else { break }
            let track = tracks[index]
            let y = Int(list.minY) + row * PlaylistLayout.rowHeight

            if selection.contains(index) {
                fill(
                    CGRect(
                        x: list.minX, y: CGFloat(y),
                        width: list.width, height: CGFloat(PlaylistLayout.rowHeight)
                    ),
                    with: NSColor(colors.selectedBackground)
                )
            }

            let color = NSColor(index == currentIndex ? colors.current : colors.normal)
            let textY = y + 2

            drawString(
                "\(index + 1).", at: Int(list.minX) + 3, textY,
                font: font, color: color, maxWidth: numberWidth
            )
            drawString(
                track.displayName,
                at: Int(list.minX) + 3 + numberWidth, textY,
                font: font, color: color,
                maxWidth: Int(list.width) - numberWidth - durationWidth - 8
            )
            drawString(
                Self.timeString(track.duration),
                at: Int(list.maxX) - durationWidth - 3, textY,
                font: font, color: color, maxWidth: durationWidth, alignRight: true
            )
        }
    }

    /// A line showing where dragged rows will land.
    private func drawDropIndicator() {
        guard let dropTarget, dragSource != nil else { return }
        let list = PlaylistLayout.listRect(in: contentSize)
        let y = list.minY + CGFloat((dropTarget - scrollOffset) * PlaylistLayout.rowHeight)
        guard y >= list.minY, y <= list.maxY else { return }
        fill(
            CGRect(x: list.minX, y: y - 1, width: list.width, height: 2),
            with: NSColor(skin.pleditColors.current)
        )
    }

    /// The readout along the bottom: how many tracks and how long they run.
    private func drawStatus() {
        let size = contentSize
        let colors = skin.pleditColors
        let font = playlistFont(size: 9)
        let total = tracks.reduce(0) { $0 + $1.duration }

        let text = tracks.isEmpty
            ? "empty"
            : "\(tracks.count) tracks  \(Self.timeString(total))"

        drawString(
            text,
            at: Int(size.width) - PlaylistLayout.bottomRightWidth + 8,
            Int(size.height) - PlaylistLayout.bottomHeight + 6,
            font: font, color: NSColor(colors.normal),
            maxWidth: PlaylistLayout.bottomRightWidth - 50
        )
    }

    static func timeString(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds.rounded())
        let hours = total / 3600
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, (total % 3600) / 60, total % 60)
        }
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    // MARK: - Hit regions

    private func menuButtonRects() -> [(Menu, CGRect)] {
        let size = contentSize
        let y = size.height - CGFloat(PlaylistLayout.bottomHeight)
            + CGFloat(PlaylistLayout.menuButtonY)
        let menus: [Menu] = [.add, .remove, .select, .misc]

        var rects: [(Menu, CGRect)] = zip(menus, PlaylistLayout.menuButtonsX).map { menu, x in
            (menu, CGRect(origin: CGPoint(x: CGFloat(x), y: y), size: PlaylistLayout.menuButtonSize))
        }
        rects.append(
            (
                .list,
                CGRect(
                    origin: CGPoint(
                        x: size.width - CGFloat(PlaylistLayout.listButtonInset), y: y
                    ),
                    size: PlaylistLayout.menuButtonSize
                )
            )
        )
        return rects
    }

    /// The bottom-right corner doubles as the resize grip.
    private func resizeGripRect() -> CGRect {
        let size = contentSize
        return CGRect(x: size.width - 20, y: size.height - 20, width: 20, height: 20)
    }

    private func closeButtonRect() -> CGRect {
        CGRect(x: contentSize.width - 11, y: 3, width: 9, height: 9)
    }

    // MARK: - Mouse

    override func mouseDown(with event: NSEvent) {
        let point = skinPoint(for: event)
        let size = contentSize

        if closeButtonRect().contains(point) {
            onClose?()
            return
        }

        if resizeGripRect().contains(point) {
            isResizing = true
            resizeAnchor = point
            resizeStartSize = size
            return
        }

        if point.y < CGFloat(PlaylistLayout.titleHeight) {
            (window as? SkinWindow)?.beginManagedDrag(with: event)
            return
        }

        if let (menu, rect) = menuButtonRects().first(where: { $0.1.contains(point) }) {
            pressedMenu = menu
            onMenu?(menu, CGPoint(x: rect.minX, y: rect.maxY))
            return
        }

        let list = PlaylistLayout.listRect(in: size)
        guard list.contains(point) else { return }

        let row = Int((point.y - list.minY) / CGFloat(PlaylistLayout.rowHeight))
        let index = scrollOffset + row
        guard tracks.indices.contains(index) else {
            selection.removeAll()
            return
        }

        if event.clickCount >= 2 {
            onPlayTrack?(index)
            return
        }

        dragSource = index

        if event.modifierFlags.contains(.command) {
            if selection.contains(index) { selection.remove(index) } else { selection.insert(index) }
        } else if event.modifierFlags.contains(.shift), let anchor = selection.min() {
            selection = Set(min(anchor, index)...max(anchor, index))
        } else {
            selection = [index]
        }
    }

    override func mouseDragged(with event: NSEvent) {
        if dragSource != nil {
            let list = PlaylistLayout.listRect(in: contentSize)
            let point = skinPoint(for: event)
            let row = Int(((point.y - list.minY) / CGFloat(PlaylistLayout.rowHeight)).rounded())
            dropTarget = max(0, min(tracks.count, scrollOffset + row))
            needsDisplay = true
            return
        }
        guard isResizing else { return }
        let point = skinPoint(for: event)
        // Whole tiles only.
        let deltaX = point.x - resizeAnchor.x
        let deltaY = point.y - resizeAnchor.y
        let steps = (
            x: (deltaX / CGFloat(PlaylistLayout.widthStep)).rounded(),
            y: (deltaY / CGFloat(PlaylistLayout.heightStep)).rounded()
        )
        let proposed = CGSize(
            width: max(
                ClassicGeometry.playlistMinSize.width,
                resizeStartSize.width + steps.x * CGFloat(PlaylistLayout.widthStep)
            ),
            height: max(
                ClassicGeometry.playlistMinSize.height,
                resizeStartSize.height + steps.y * CGFloat(PlaylistLayout.heightStep)
            )
        )
        onResize?(proposed)
    }

    override func mouseUp(with event: NSEvent) {
        if let dropTarget, let dragSource, dropTarget != dragSource, !selection.isEmpty {
            onMoveTracks?(selection, dropTarget)
        }
        dragSource = nil
        dropTarget = nil
        isResizing = false
        pressedMenu = nil
        needsDisplay = true
    }

    override func scrollWheel(with event: NSEvent) {
        let rows = PlaylistLayout.visibleRows(in: contentSize)
        let maximum = max(0, tracks.count - rows)
        let delta = Int(event.scrollingDeltaY.rounded())
        scrollOffset = max(0, min(maximum, scrollOffset - delta))
    }

    /// Keeps the playing track on screen when it changes by itself.
    func scrollToCurrent() {
        guard let currentIndex else { return }
        let rows = PlaylistLayout.visibleRows(in: contentSize)
        if currentIndex < scrollOffset {
            scrollOffset = currentIndex
        } else if currentIndex >= scrollOffset + rows {
            scrollOffset = max(0, currentIndex - rows + 1)
        }
    }
}
