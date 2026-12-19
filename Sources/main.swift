import SwiftUI

// The notebook can fill the current display without moving to a new Space.
final class ChecklistWindow: NSWindow {
    private var previousFrame: NSRect?
    private var previousMask: StyleMask = []
    var fillsScreen: Bool { previousFrame != nil || styleMask.contains(.fullScreen) }
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func becomeKey() {
        super.becomeKey()
        if previousFrame != nil { NSApp.presentationOptions = [.autoHideDock, .autoHideMenuBar] }
    }

    override func resignKey() {
        if previousFrame != nil { NSApp.presentationOptions = [] }
        super.resignKey()
    }

    @objc func fillDisplay() {
        if styleMask.contains(.fullScreen) {
            toggleFullScreen(nil)
        } else if let saved = previousFrame {
            previousFrame = nil
            NSApp.presentationOptions = []
            styleMask = previousMask
            setFrame(saved, display: true)
            setFrameAutosaveName("WorkTrackerAdmin")
        } else if let screen = screen ?? NSScreen.main {
            previousFrame = frame
            previousMask = styleMask
            setFrameAutosaveName("")
            styleMask = .borderless
            NSApp.presentationOptions = [.autoHideDock, .autoHideMenuBar]
            setFrame(screen.frame, display: true)
            makeKeyAndOrderFront(nil)
        }
    }

    override func cancelOperation(_ sender: Any?) {
        if fillsScreen { fillDisplay() } else { super.cancelOperation(sender) }
    }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = Store()
    var panel: ChecklistWindow!
    var status: NSStatusItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        let main = NSMenu()
        let appMenu = NSMenu()
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = appMenu
        appMenu.addItem(withTitle: "Show WorkTracker", action: #selector(showPanel), keyEquivalent: "1").target = self
        appMenu.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit WorkTracker", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let edit = NSMenu(title: "Edit")
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = edit
        for (name,key) in [("Undo","z"),("Redo","Z"),("Cut","x"),("Copy","c"),("Paste","v"),("Select All","a")] {
            edit.addItem(withTitle: name, action: NSSelectorFromString(name == "Select All" ? "selectAll:" : name.lowercased() + ":"), keyEquivalent: key)
        }
        let view = NSMenu(title: "View")
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = view
        view.addItem(withTitle: "Toggle Checklist Full Screen", action: #selector(ChecklistWindow.fillDisplay), keyEquivalent: "f").keyEquivalentModifierMask = [.command, .control]
        NSApp.mainMenu = main
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "WorkTracker")
        status.button?.target = self
        status.button?.action = #selector(showPanel)
        panel = ChecklistWindow(contentRect: NSRect(x: 0, y: 0, width: 610, height: 560), styleMask: [.titled,.closable,.miniaturizable,.resizable], backing: .buffered, defer: false)
        panel.title = "WorkTracker"
        panel.appearance = NSAppearance(named: .aqua)
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.fullScreenPrimary]
        panel.tabbingMode = .disallowed
        panel.contentView = NSHostingView(rootView: AdminView(store: store, fillDisplay: { [weak self] in self?.panel.fillDisplay() }))
        panel.center()
        panel.setFrameAutosaveName("WorkTrackerAdmin")
        showPanel()
    }

    @objc func showPanel() {
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPanel()
        return true
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
