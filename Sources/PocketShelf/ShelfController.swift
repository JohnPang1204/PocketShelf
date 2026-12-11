import AppKit
import Quartz

/// Owns one floating shelf: its window, its items, drag-out and all shelf actions.
final class ShelfController: NSObject {
    static let compactSize = NSSize(width: 176, height: 204)
    static let expandedSize = NSSize(width: 280, height: 360)

    let panel: ShelfPanel
    private(set) var items: [ShelfItem] = []
    private(set) var isExpanded = false
    var onClose: ((ShelfController) -> Void)?

    private var rootView: ShelfRootView!
    private var draggingIDs = Set<UUID>()
    private var isClosing = false

    init(center: NSPoint) {
        let size = ShelfController.compactSize
        let frame = ShelfController.constrain(
            NSRect(x: center.x - size.width / 2, y: center.y - size.height / 2,
                   width: size.width, height: size.height))
        panel = ShelfPanel(contentRect: frame)
        super.init()

        rootView = ShelfRootView(controller: self, frame: NSRect(origin: .zero, size: size))
        panel.contentView = rootView
        panel.shelfController = self
        reload()
    }

    // MARK: - Showing / closing

    func show() {
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.18
            self.panel.animator().alphaValue = 1
        }
    }

    @objc func closeAction() {
        guard !isClosing else { return }
        isClosing = true

        if QLPreviewPanel.sharedPreviewPanelExists(),
           let ql = QLPreviewPanel.shared(), ql.isVisible,
           (ql.dataSource as AnyObject?) === self {
            ql.orderOut(nil)
        }

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.15
            self.panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            guard let self else { return }
            self.panel.orderOut(nil)
            self.onClose?(self)
        })
    }

    // MARK: - Items

    var fileURLs: [URL] { items.compactMap(\.fileURL) }

    func add(_ newItems: [ShelfItem]) {
        let existing = Set(fileURLs.map(\.standardizedFileURL))
        let fresh = newItems.filter { item in
            guard let url = item.fileURL else { return true }
            return !existing.contains(url.standardizedFileURL)
        }
        guard !fresh.isEmpty else { return }
        items.append(contentsOf: fresh)
        for item in fresh {
            item.loadThumbnail { [weak self] in self?.reload() }
        }
        reload()
    }

    func remove(ids: Set<UUID>) {
        items.removeAll { ids.contains($0.id) }
        if items.isEmpty && isExpanded { setExpanded(false) }
        reload()
    }

    func remove(_ item: ShelfItem) {
        remove(ids: [item.id])
    }

    func open(_ item: ShelfItem) {
        guard let url = item.openableURL else { return }
        NSWorkspace.shared.open(url)
    }

    func reload() {
        rootView?.reload(items: items, expanded: isExpanded)
    }

    // MARK: - Compact / list mode

    @objc func toggleExpandedAction() {
        setExpanded(!isExpanded)
    }

    func setExpanded(_ expanded: Bool) {
        guard expanded != isExpanded else { return }
        if expanded && items.isEmpty { return }
        isExpanded = expanded

        let size = expanded ? ShelfController.expandedSize : ShelfController.compactSize
        let old = panel.frame
        // Keep the top edge and horizontal centre where they were.
        var frame = NSRect(x: old.midX - size.width / 2, y: old.maxY - size.height,
                           width: size.width, height: size.height)
        frame = ShelfController.constrain(frame)

        reload()
        panel.setFrame(frame, display: true, animate: true)
        panel.invalidateShadow()
    }

    static func constrain(_ frame: NSRect) -> NSRect {
        let center = NSPoint(x: frame.midX, y: frame.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(center) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return frame }
        var r = frame
        r.origin.x = min(max(r.minX, visible.minX + 8), visible.maxX - r.width - 8)
        r.origin.y = min(max(r.minY, visible.minY + 8), visible.maxY - r.height - 8)
        return r
    }

    // MARK: - Drag out

    func beginDrag(_ dragItems: [ShelfItem], from view: NSView, event: NSEvent) {
        guard !dragItems.isEmpty else { return }
        draggingIDs = Set(dragItems.map(\.id))

        let p = view.convert(event.locationInWindow, from: nil)
        let draggingItems: [NSDraggingItem] = dragItems.enumerated().map { index, item in
            let d = NSDraggingItem(pasteboardWriter: item.pasteboardWriter)
            let offset = CGFloat(min(index, 4)) * 4
            d.setDraggingFrame(NSRect(x: p.x - 28 + offset, y: p.y - 28 - offset, width: 56, height: 56),
                               contents: item.thumbnail)
            return d
        }
        let session = view.beginDraggingSession(with: draggingItems, event: event, source: self)
        session.draggingFormation = .stack
        session.animatesToStartingPositionsOnCancelOrFail = true
    }

    // MARK: - Actions (menu)

    @objc func showActions(_ sender: NSButton) {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let hasItems = !items.isEmpty
        let hasFiles = !fileURLs.isEmpty

        func add(_ title: String, _ action: Selector, _ symbol: String, enabled: Bool) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            item.isEnabled = enabled
            menu.addItem(item)
        }

        add("Quick Look", #selector(quickLookAction), "eye", enabled: hasFiles)
        add("Share…", #selector(shareAction), "square.and.arrow.up", enabled: hasItems)
        add("AirDrop", #selector(airDropAction), "dot.radiowaves.left.and.right", enabled: hasFiles)
        menu.addItem(.separator())
        add("Copy", #selector(copyAction), "doc.on.doc", enabled: hasItems)
        add("Copy File Paths", #selector(copyPathsAction), "text.cursor", enabled: hasFiles)
        add("Show in Finder", #selector(revealAction), "folder", enabled: hasFiles)
        add("Copy to Folder…", #selector(copyToFolderAction), "folder.badge.plus", enabled: hasFiles)
        add("Compress to ZIP", #selector(zipAction), "doc.zipper", enabled: hasFiles)
        menu.addItem(.separator())
        add("Add from Clipboard", #selector(pasteAction), "doc.on.clipboard", enabled: true)
        add("Clear Shelf", #selector(clearAction), "trash", enabled: hasItems)

        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 4), in: sender)
    }

    @objc func quickLookAction() { toggleQuickLook() }

    func toggleQuickLook() {
        guard !fileURLs.isEmpty, let ql = QLPreviewPanel.shared() else { return }
        if QLPreviewPanel.sharedPreviewPanelExists() && ql.isVisible {
            ql.orderOut(nil)
        } else {
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKey()
            ql.makeKeyAndOrderFront(nil)
            ql.reloadData()
        }
    }

    @objc func shareAction() {
        guard !items.isEmpty else { return }
        NSApp.activate(ignoringOtherApps: true)
        let anchor = rootView.header.menuButton
        let picker = NSSharingServicePicker(items: items.map(\.shareObject))
        picker.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
    }

    @objc func airDropAction() {
        let urls = fileURLs
        guard !urls.isEmpty, let service = NSSharingService(named: .sendViaAirDrop) else { return }
        NSApp.activate(ignoringOtherApps: true)
        service.perform(withItems: urls)
    }

    @objc func copyAction() {
        guard !items.isEmpty else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects(items.map(\.pasteboardWriter))
    }

    @objc func copyPathsAction() {
        let paths = fileURLs.map(\.path)
        guard !paths.isEmpty else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(paths.joined(separator: "\n"), forType: .string)
    }

    @objc func revealAction() {
        NSWorkspace.shared.activateFileViewerSelecting(fileURLs)
    }

    @objc func copyToFolderAction() {
        let urls = fileURLs
        guard !urls.isEmpty else { return }
        NSApp.activate(ignoringOtherApps: true)
        let openPanel = NSOpenPanel()
        openPanel.canChooseFiles = false
        openPanel.canChooseDirectories = true
        openPanel.canCreateDirectories = true
        openPanel.allowsMultipleSelection = false
        openPanel.prompt = "Copy Here"
        openPanel.message = "Choose where to copy \(urls.count) item(s)"
        openPanel.begin { response in
            guard response == .OK, let folder = openPanel.url else { return }
            DispatchQueue.global(qos: .userInitiated).async {
                for url in urls {
                    let destination = FileOps.uniqueDestination(for: url.lastPathComponent, in: folder)
                    try? FileManager.default.copyItem(at: url, to: destination)
                }
            }
        }
    }

    @objc func zipAction() {
        let urls = fileURLs
        guard !urls.isEmpty else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let result = FileOps.zip(urls)
            DispatchQueue.main.async { [weak self] in
                if let result {
                    self?.add([ShelfItem(.file(result))])
                } else {
                    NSSound.beep()
                }
            }
        }
    }

    @objc func pasteAction() {
        ShelfItem.read(from: .general) { [weak self] newItems in
            self?.add(newItems)
        }
    }

    @objc func clearAction() {
        remove(ids: Set(items.map(\.id)))
    }
}

// MARK: - NSDraggingSource

extension ShelfController: NSDraggingSource {
    func draggingSession(_ session: NSDraggingSession,
                         sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        switch context {
        case .outsideApplication:
            // Like dragging from Finder: same disk = move, other disk = copy, ⌥ = copy, ⌘⌥ = alias.
            return [.copy, .move, .link, .generic, .delete]
        default:
            return [.copy, .generic]
        }
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint,
                         operation: NSDragOperation) {
        let ids = draggingIDs
        draggingIDs = []
        guard !operation.isEmpty else { return }   // cancelled

        // A move/trash makes the old reference stale, so always drop it from the shelf.
        let mustRemove = operation.contains(.move) || operation.contains(.delete)
        if mustRemove || Settings.shared.removeAfterDragOut {
            remove(ids: ids)
            if items.isEmpty { closeAction() }
        }
    }
}

// MARK: - Quick Look data source

extension ShelfController: QLPreviewPanelDataSource {
    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        fileURLs.count
    }

    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! {
        fileURLs[index] as NSURL
    }
}
