import AppKit

/// Keeps track of every open shelf.
final class ShelfManager {
    static let shared = ShelfManager()
    private(set) var shelves: [ShelfController] = []

    @discardableResult
    func newShelf(at point: NSPoint? = nil, items: [ShelfItem] = []) -> ShelfController {
        let shelf = ShelfController(center: point ?? NSEvent.mouseLocation)
        shelf.onClose = { [weak self] closed in
            self?.shelves.removeAll { $0 === closed }
        }
        shelves.append(shelf)
        if !items.isEmpty { shelf.add(items) }
        shelf.show()
        return shelf
    }

    /// Called by the shake detector mid-drag.
    func shakeTriggered(at point: NSPoint) {
        // Already hovering over a shelf? Don't stack another one on top.
        if shelves.contains(where: { $0.panel.frame.contains(point) }) { return }
        newShelf(at: point)
    }

    func newShelfFromClipboard() {
        let shelf = newShelf()
        ShelfItem.read(from: .general) { [weak shelf] items in
            shelf?.add(items)
        }
    }

    func closeAll() {
        shelves.forEach { $0.closeAction() }
    }
}
