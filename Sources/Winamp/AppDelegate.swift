import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var mainWindow: SkinWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let window = SkinWindow(unscaledContentSize: ClassicGeometry.mainSize)

        // Phase 0 placeholder. Phase 3 replaces this with the skinned content
        // view; until then a flat fill proves the window geometry is right.
        window.backgroundColor = NSColor(srgbRed: 0.145, green: 0.153, blue: 0.161, alpha: 1)

        positionForFirstLaunch(window)
        window.makeKeyAndOrderFront(nil)
        mainWindow = window
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    /// Upper-left quadrant, roughly where Winamp used to land on a fresh
    /// install. Phase 9 replaces this with restored positions.
    private func positionForFirstLaunch(_ window: SkinWindow) {
        guard let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        let origin = CGPoint(
            x: visible.minX + 80,
            y: visible.maxY - window.frame.height - 80
        )
        window.setFrameOrigin(origin)
    }
}
