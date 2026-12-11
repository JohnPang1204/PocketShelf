import AppKit

/// Watches for a real drag-and-drop session happening in *any* app and fires when the
/// user shakes the pointer left/right (or holds Shift, if enabled) while dragging.
///
/// How it works:
/// 1. A global monitor sees every left-mouse-down in other apps (no Accessibility permission needed).
/// 2. While the button is held, we poll the pointer at 60 Hz.
/// 3. A drag session is "real" only once the system drag pasteboard's changeCount changes —
///    that filters out window moves, text selection, rubber-band selection, etc.
/// 4. Horizontal direction reversals (with hysteresis so jitter doesn't count) inside a short
///    time window = shake.
final class DragShakeDetector {
    var onTrigger: ((NSPoint) -> Void)?

    private var monitor: Any?
    private var timer: Timer?

    private var baseChangeCount = 0
    private var direction = 0            // -1 left, 0 unknown, 1 right
    private var extremeX: CGFloat = 0    // furthest x reached in the current direction
    private var reversals: [TimeInterval] = []
    private var fired = false

    private let minTravel: CGFloat = 22          // points the pointer must travel before a turn counts
    private let timeWindow: TimeInterval = 0.75  // reversals must happen within this window

    func start() {
        guard monitor == nil else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] _ in
            self?.beginTracking()
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        timer?.invalidate()
        timer = nil
    }

    private func beginTracking() {
        timer?.invalidate()
        baseChangeCount = NSPasteboard(name: .drag).changeCount
        direction = 0
        extremeX = NSEvent.mouseLocation.x
        reversals = []
        fired = false

        let t = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func tick() {
        // Button released → stop polling.
        guard NSEvent.pressedMouseButtons & 1 == 1 else {
            timer?.invalidate()
            timer = nil
            return
        }
        guard !fired else { return }

        // Only react while an actual drag-and-drop session is running.
        guard NSPasteboard(name: .drag).changeCount != baseChangeCount else { return }

        let settings = Settings.shared
        let location = NSEvent.mouseLocation

        if settings.shiftToOpen && NSEvent.modifierFlags.contains(.shift) {
            fire(at: location)
            return
        }
        guard settings.shakeEnabled else { return }

        let now = ProcessInfo.processInfo.systemUptime
        let x = location.x

        switch direction {
        case 0:
            if abs(x - extremeX) >= minTravel {
                direction = x > extremeX ? 1 : -1
                extremeX = x
            }
        case 1:
            if x > extremeX {
                extremeX = x
            } else if extremeX - x >= minTravel {
                reversals.append(now)
                direction = -1
                extremeX = x
            }
        default:
            if x < extremeX {
                extremeX = x
            } else if x - extremeX >= minTravel {
                reversals.append(now)
                direction = 1
                extremeX = x
            }
        }

        reversals.removeAll { now - $0 > timeWindow }
        if reversals.count >= settings.sensitivity.requiredReversals {
            fire(at: location)
        }
    }

    private func fire(at point: NSPoint) {
        fired = true
        reversals = []
        onTrigger?(point)
    }
}
