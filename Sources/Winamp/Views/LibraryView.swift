import AppKit
import WinampSkin

/// The media library's view.
///
/// Drawn with the playlist's own chrome rather than the `GEN` sprites the
/// original used for this window. `GEN`'s coordinates are the one part of the
/// atlas this project has not verified against real skins, and building a whole
/// window on unverified numbers would be guessing. The playlist sprites are
/// proven, and the result stays consistent with the rest of the player.
final class LibraryView: SpriteView {
    var entries: [MediaLibrary.Entry] = [] { didSet { needsDisplay = true } }
    var query = "" { didSet { needsDisplay = true } }
    var selection: Set<Int> = [] { didSet { needsDisplay = true } }
    var scrollOffset = 0 { didSet { needsDisplay = true } }
    var statusText = ""

    var onQueryChanged: ((String) -> Void)?
    var onPlay: (([Int]) -> Void)?
    var onEnqueue: (([Int]) -> Void)?
    var onAddFolder: (() -> Void)?
    var onClose: (() -> Void)?
    var onResize: ((CGSize) -> Void)?

    private var isResizing = false
    private var resizeAnchor = CGPoint.zero
    private var resizeStartSize = CGSize.zero

    private let searchHeight = 14

    private var contentSize: CGSize {
        CGSize(width: bounds.width / scale, height: bounds.height / scale)
    }

    override var acceptsFirstResponder: Bool { true }

    // MARK: - Layout

    private var searchRect: CGRect {
        let list = PlaylistLayout.listRect(in: contentSize)
        return CGRect(x: list.minX, y: list.minY, width: list.width, height: CGFloat(searchHeight))
    }

    private var resultsRect: CGRect {
        let list = PlaylistLayout.listRect(in: contentSize)
        return CGRect(
            x: list.minX, y: list.minY + CGFloat(searchHeight),
            width: list.width, height: list.height - CGFloat(searchHeight)
        )
    }

    private var visibleRows: Int {
        max(1, Int(resultsRect.height) / PlaylistLayout.rowHeight)
    }

    private func addFolderRect() -> CGRect {
        let size = contentSize
        return CGRect(
            x: 11,
            y: size.height - CGFloat(PlaylistLayout.bottomHeight) + CGFloat(PlaylistLayout.menuButtonY),
            width: 22, height: 18
        )
    }

    private func closeButtonRect() -> CGRect {
        CGRect(x: contentSize.width - 11, y: 3, width: 9, height: 9)
    }

    private func resizeGripRect() -> CGRect {
        let size = contentSize
        return CGRect(x: size.width - 20, y: size.height - 20, width: 20, height: 20)
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        drawChrome()
        drawSearch()
        drawResults()
        drawStatus()
    }

    private func drawChrome() {
        let size = contentSize
        let width = Int(size.width)
        let height = Int(size.height)
        let focused = window?.isKeyWindow ?? false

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
        // Deliberately no title plate here: the playlist's plate has the word
        // "PLAYLIST" painted into it, and this is not the playlist. Tiling
        // straight across leaves clean chrome to write our own name on.

        var y = PlaylistLayout.titleHeight
        while y < height - PlaylistLayout.bottomHeight {
            draw(.playlistLeftTile, at: 0, y)
            draw(.playlistRightTile, at: width - PlaylistLayout.rightEdge, y)
            y += Int(PlaylistLayout.leftTile.height)
        }

        let bottomY = height - PlaylistLayout.bottomHeight
        var bottomX = PlaylistLayout.bottomLeftWidth
        while bottomX < width - PlaylistLayout.bottomRightWidth {
            draw(.playlistBottomTile, at: bottomX, bottomY)
            bottomX += PlaylistLayout.topTileWidth
        }
        draw(.playlistBottomLeftCorner, at: 0, bottomY)
        draw(.playlistBottomRightCorner, at: width - PlaylistLayout.bottomRightWidth, bottomY)

        // The window's own name, over the playlist's title plate.
        let colors = skin.pleditColors
        drawString(
            "library", at: (width - 30) / 2, 6,
            font: playlistFont(size: 9), color: NSColor(colors.current)
        )
    }

    private func drawSearch() {
        let colors = skin.pleditColors
        let rect = searchRect
        fill(rect, with: NSColor(colors.normalBackground))
        fill(
            CGRect(x: rect.minX, y: rect.maxY - 1, width: rect.width, height: 1),
            with: NSColor(colors.normal)
        )

        let text = query.isEmpty ? "type to search" : query
        let color = query.isEmpty ? NSColor(colors.normal).withAlphaComponent(0.5) : NSColor(colors.current)
        drawString(
            "> " + text, at: Int(rect.minX) + 3, Int(rect.minY) + 3,
            font: playlistFont(size: 9), color: color, maxWidth: Int(rect.width) - 8
        )
    }

    private func drawResults() {
        let colors = skin.pleditColors
        let rect = resultsRect
        fill(rect, with: NSColor(colors.normalBackground))

        let font = playlistFont(size: 9)
        let durationWidth = 40

        for row in 0..<visibleRows {
            let index = scrollOffset + row
            guard entries.indices.contains(index) else { break }
            let entry = entries[index]
            let y = Int(rect.minY) + row * PlaylistLayout.rowHeight

            if selection.contains(index) {
                fill(
                    CGRect(
                        x: rect.minX, y: CGFloat(y),
                        width: rect.width, height: CGFloat(PlaylistLayout.rowHeight)
                    ),
                    with: NSColor(colors.selectedBackground)
                )
            }

            drawString(
                entry.displayName, at: Int(rect.minX) + 3, y + 2,
                font: font, color: NSColor(colors.normal),
                maxWidth: Int(rect.width) - durationWidth - 8
            )
            drawString(
                PlaylistView.timeString(entry.duration),
                at: Int(rect.maxX) - durationWidth - 3, y + 2,
                font: font, color: NSColor(colors.normal),
                maxWidth: durationWidth, alignRight: true
            )
        }
    }

    private func drawStatus() {
        let size = contentSize
        drawString(
            statusText,
            at: Int(size.width) - PlaylistLayout.bottomRightWidth + 8,
            Int(size.height) - PlaylistLayout.bottomHeight + 6,
            font: playlistFont(size: 9),
            color: NSColor(skin.pleditColors.normal),
            maxWidth: PlaylistLayout.bottomRightWidth - 20
        )
    }

    // MARK: - Keyboard

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 51:  // delete
            if !query.isEmpty {
                query.removeLast()
                onQueryChanged?(query)
            }
        case 36:  // return
            onEnqueue?(selection.sorted())
        case 53:  // escape
            query = ""
            onQueryChanged?(query)
        case 125:  // arrow down
            moveSelection(by: 1)
        case 126:  // arrow up
            moveSelection(by: -1)
        default:
            guard let characters = event.charactersIgnoringModifiers,
                !characters.isEmpty,
                !event.modifierFlags.contains(.command)
            else { return }
            let printable = characters.filter { !$0.isNewline && $0.asciiValue ?? 32 >= 32 }
            guard !printable.isEmpty else { return }
            query += printable
            onQueryChanged?(query)
        }
    }

    private func moveSelection(by delta: Int) {
        let current = selection.min() ?? -1
        let next = max(0, min(entries.count - 1, current + delta))
        selection = [next]
        if next < scrollOffset { scrollOffset = next }
        if next >= scrollOffset + visibleRows { scrollOffset = next - visibleRows + 1 }
    }

    // MARK: - Mouse

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let point = skinPoint(for: event)

        if closeButtonRect().contains(point) {
            onClose?()
            return
        }
        if addFolderRect().contains(point) {
            onAddFolder?()
            return
        }
        if resizeGripRect().contains(point) {
            isResizing = true
            resizeAnchor = point
            resizeStartSize = contentSize
            return
        }
        if point.y < CGFloat(PlaylistLayout.titleHeight) {
            (window as? SkinWindow)?.beginManagedDrag(with: event)
            return
        }

        let rect = resultsRect
        guard rect.contains(point) else { return }
        let row = Int((point.y - rect.minY) / CGFloat(PlaylistLayout.rowHeight))
        let index = scrollOffset + row
        guard entries.indices.contains(index) else { return }

        if event.clickCount >= 2 {
            onPlay?([index])
            return
        }
        if event.modifierFlags.contains(.command) {
            if selection.contains(index) { selection.remove(index) } else { selection.insert(index) }
        } else if event.modifierFlags.contains(.shift), let anchor = selection.min() {
            selection = Set(min(anchor, index)...max(anchor, index))
        } else {
            selection = [index]
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard isResizing else { return }
        let point = skinPoint(for: event)
        let steps = (
            x: ((point.x - resizeAnchor.x) / CGFloat(PlaylistLayout.widthStep)).rounded(),
            y: ((point.y - resizeAnchor.y) / CGFloat(PlaylistLayout.heightStep)).rounded()
        )
        onResize?(
            CGSize(
                width: max(
                    ClassicGeometry.playlistMinSize.width,
                    resizeStartSize.width + steps.x * CGFloat(PlaylistLayout.widthStep)
                ),
                height: max(
                    ClassicGeometry.playlistMinSize.height,
                    resizeStartSize.height + steps.y * CGFloat(PlaylistLayout.heightStep)
                )
            )
        )
    }

    override func mouseUp(with event: NSEvent) {
        isResizing = false
    }

    override func scrollWheel(with event: NSEvent) {
        let maximum = max(0, entries.count - visibleRows)
        scrollOffset = max(0, min(maximum, scrollOffset - Int(event.scrollingDeltaY.rounded())))
    }
}
