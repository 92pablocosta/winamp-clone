import AppKit

let app = NSApplication.shared
let delegate = AppDelegate()

app.delegate = delegate
MainMenu.install(into: app)
app.setActivationPolicy(.regular)
app.activate(ignoringOtherApps: true)
app.run()
