import AppKit

final class Logger: NSObject, NSApplicationDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let server = Process()
    let output = Pipe()
    var ready = false
    var quitting = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        item.button?.image = NSImage(systemSymbolName: "chart.bar.fill", accessibilityDescription: "Claude Code Logger")
        item.button?.toolTip = "Claude Code Logger"
        let menu = NSMenu()
        for (title, action) in [("Open Dashboard", #selector(openDashboard)), ("Open Demo", #selector(openDemo)), ("Quit Claude Code Logger", #selector(quit))] {
            menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
        }
        item.menu = menu
        let resources = Bundle.main.resourceURL!
        do {
            let node = try String(contentsOf: resources.appendingPathComponent("node-path"), encoding: .utf8)
            server.executableURL = URL(fileURLWithPath: node)
            server.arguments = [resources.appendingPathComponent("server.js").path, "--no-open", "--ready"]
            server.environment = ProcessInfo.processInfo.environment.merging(["PORT": "4317"]) { _, new in new }
            server.standardOutput = output
            server.terminationHandler = { _ in
                DispatchQueue.main.async {
                    if !self.quitting { self.fail("Check that port 4317 is free and Node.js is installed.") }
                }
            }
            try server.run()
            DispatchQueue.global().async {
                let signal = self.output.fileHandleForReading.readData(ofLength: 5)
                DispatchQueue.main.async {
                    guard signal == Data("READY".utf8), self.server.isRunning else { return }
                    self.ready = true
                    self.openDashboard()
                }
            }
        } catch { fail("Run the installer again with Node.js 18 or newer. " + error.localizedDescription) }
    }

    func fail(_ message: String) {
        let alert = NSAlert()
        alert.messageText = "Claude Code Logger could not run"
        alert.informativeText = message
        alert.runModal()
        quit()
    }

    func show(_ suffix: String) {
        if ready { NSWorkspace.shared.open(URL(string: "http://localhost:4317/" + suffix)!) }
    }

    @objc func openDashboard() { show("") }
    @objc func openDemo() { show("?demo") }
    @objc func quit() { NSApp.terminate(nil) }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openDashboard()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        quitting = true
        if server.isRunning { server.terminate() }
    }
}

let app = NSApplication.shared
let delegate = Logger()
app.delegate = delegate
app.run()
