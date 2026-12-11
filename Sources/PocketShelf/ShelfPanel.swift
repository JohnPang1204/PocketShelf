import AppKit
import Quartz

/// Borderless floating panel that never steals focus from the app you're working in,
/// follows you across Spaces and shows over full-screen apps.
final class ShelfPanel: NSPanel {
    weak var shelfController: ShelfController?

    init(contentRect: NSRect) {
        super.init(contentRect: contentRect,
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered,
                   defer: false)
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovableByWindowBackground = true
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        animationBehavior = .utilityWindow
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 49: // space
            shelfController?.toggleQuickLook()
        case 53: // escape
            if shelfController?.isExpanded == true { shelfController?.setExpanded(false) }
        default:
            super.keyDown(with: event)
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.contains(.command),
              let key = event.charactersIgnoringModifiers?.lowercased() else {
            return super.performKeyEquivalent(with: event)
        }
        switch key {
        case "w": shelfController?.closeAction(); return true
        case "c": shelfController?.copyAction(); return true
        case "v": shelfController?.pasteAction(); return true
        default: return super.performKeyEquivalent(with: event)
        }
    }

    // MARK: Quick Look panel control (found via the responder chain)

    override func acceptsPreviewPanelControl(_ panel: QLPreviewPanel!) -> Bool { true }

    override func beginPreviewPanelControl(_ panel: QLPreviewPanel!) {
        panel.dataSource = shelfController
    }

    override func endPreviewPanelControl(_ panel: QLPreviewPanel!) {
        panel.dataSource = nil
    }
}
