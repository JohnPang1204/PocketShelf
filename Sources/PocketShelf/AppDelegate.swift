import AppKit
import Carbon
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let shakeDetector = DragShakeDetector()
    private var newShelfHotKey: HotKey?

    func applicationDidFinishLaunching(_ notification: Notification) {
        TempStore.cleanUp()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "tray.and.arrow.down.fill",
                                   accessibilityDescription: "PocketShelf")
            button.image?.isTemplate = true
            // Let people drop files straight onto the menu-bar icon.
            button.window?.registerForDraggedTypes(ShelfItem.acceptedTypes)
            button.window?.delegate = self
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        shakeDetector.onTrigger = { point in
            ShelfManager.shared.shakeTriggered(at: point)
        }
        shakeDetector.start()

        // ⌃⌥D → new empty shelf at the pointer
        newShelfHotKey = HotKey(keyCode: kVK_ANSI_D, modifiers: controlKey | optionKey) {
            ShelfManager.shared.newShelf()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        shakeDetector.stop()
    }

    // MARK: - Menu actions

    @objc private func newShelf() { ShelfManager.shared.newShelf() }
    @objc private func newShelfFromClipboard() { ShelfManager.shared.newShelfFromClipboard() }
    @objc private func closeAllShelves() { ShelfManager.shared.closeAll() }

    @objc private func toggleShake() { Settings.shared.shakeEnabled.toggle() }
    @objc private func toggleShift() { Settings.shared.shiftToOpen.toggle() }
    @objc private func toggleRemoveAfterDrag() { Settings.shared.removeAfterDragOut.toggle() }

    @objc private func setSensitivity(_ sender: NSMenuItem) {
        if let value = Settings.Sensitivity(rawValue: sender.tag) {
            Settings.shared.sensitivity = value
        }
    }

    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.messageText = "Couldn't change Launch at Login"
            alert.informativeText = "Move PocketShelf into your Applications folder and try again.\n\n\(error.localizedDescription)"
            alert.runModal()
        }
    }

    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "PocketShelf",
            .credits: NSAttributedString(string: "Shake while dragging to open a shelf.\nHotkey: ⌃⌥D"),
        ])
    }
}

// MARK: - Status-bar menu (rebuilt each time it opens so checkmarks stay current)

extension AppDelegate: NSMenuDelegate {
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let settings = Settings.shared

        func item(_ title: String, _ action: Selector?, key: String = "",
                  state: Bool? = nil, enabled: Bool = true) -> NSMenuItem {
            let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
            i.target = self
            if let state { i.state = state ? .on : .off }
            i.isEnabled = enabled
            return i
        }

        let newItem = item("New Shelf", #selector(newShelf), key: "d")
        newItem.keyEquivalentModifierMask = [.control, .option]
        menu.addItem(newItem)
        menu.addItem(item("New Shelf from Clipboard", #selector(newShelfFromClipboard)))
        let openCount = ShelfManager.shared.shelves.count
        menu.addItem(item(openCount > 0 ? "Close All Shelves (\(openCount))" : "Close All Shelves",
                          #selector(closeAllShelves), enabled: openCount > 0))

        menu.addItem(.separator())
        menu.addItem(item("Shake to Open Shelf", #selector(toggleShake), state: settings.shakeEnabled))

        let sensitivityItem = NSMenuItem(title: "Shake Sensitivity", action: nil, keyEquivalent: "")
        let sub = NSMenu()
        for level in Settings.Sensitivity.allCases {
            let i = item(level.title, #selector(setSensitivity(_:)), state: settings.sensitivity == level)
            i.tag = level.rawValue
            sub.addItem(i)
        }
        sensitivityItem.submenu = sub
        menu.addItem(sensitivityItem)

        menu.addItem(item("Hold ⇧ While Dragging to Open", #selector(toggleShift), state: settings.shiftToOpen))
        menu.addItem(item("Remove Items After Dragging Out", #selector(toggleRemoveAfterDrag),
                          state: settings.removeAfterDragOut))
        menu.addItem(item("Launch at Login", #selector(toggleLaunchAtLogin),
                          state: SMAppService.mainApp.status == .enabled))

        menu.addItem(.separator())
        menu.addItem(item("About PocketShelf", #selector(showAbout)))
        let quit = NSMenuItem(title: "Quit PocketShelf", action: #selector(NSApplication.terminate(_:)),
                              keyEquivalent: "q")
        menu.addItem(quit)
    }
}

// MARK: - Dropping onto the menu-bar icon

extension AppDelegate: NSWindowDelegate, NSDraggingDestination {
    func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        .copy
    }

    func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        var point = NSEvent.mouseLocation
        if let frame = statusItem.button?.window?.frame {
            point = NSPoint(x: frame.midX, y: frame.minY - ShelfController.compactSize.height / 2 - 8)
        }
        let shelf = ShelfManager.shared.newShelf(at: point)
        ShelfItem.read(from: sender.draggingPasteboard) { [weak shelf] items in
            shelf?.add(items)
        }
        return true
    }
}
