import AppKit

// MARK: - Small building blocks

final class IconButton: NSButton {
    convenience init(symbol: String, tip: String, target: AnyObject?, action: Selector, size: CGFloat = 22) {
        self.init(frame: .zero)
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: tip)
        symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        imagePosition = .imageOnly
        isBordered = false
        contentTintColor = .secondaryLabelColor
        toolTip = tip
        self.target = target
        self.action = action
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: size).isActive = true
        heightAnchor.constraint(equalToConstant: size).isActive = true
    }

    func setSymbol(_ symbol: String) {
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: toolTip)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// A view that never receives mouse events (used for the drop highlight overlay).
final class PassthroughView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

// MARK: - Root (background + drop target)

final class ShelfRootView: NSVisualEffectView {
    weak var controller: ShelfController?
    let header: ShelfHeaderView
    let stackArea = ShelfStackView()
    let listArea = ShelfListView()
    private let highlight = PassthroughView()

    init(controller: ShelfController, frame: NSRect) {
        self.controller = controller
        header = ShelfHeaderView(controller: controller)
        super.init(frame: frame)

        material = .popover
        blendingMode = .behindWindow
        state = .active
        maskImage = ShelfRootView.roundedMask(radius: 16)
        autoresizingMask = [.width, .height]

        stackArea.controller = controller
        listArea.controller = controller

        highlight.wantsLayer = true
        highlight.layer?.cornerRadius = 14
        highlight.layer?.borderWidth = 2.5
        highlight.layer?.borderColor = NSColor.controlAccentColor.cgColor
        highlight.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.08).cgColor
        highlight.isHidden = true

        for v in [header, stackArea, listArea, highlight] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: topAnchor),
            header.leadingAnchor.constraint(equalTo: leadingAnchor),
            header.trailingAnchor.constraint(equalTo: trailingAnchor),
            header.heightAnchor.constraint(equalToConstant: 32),

            stackArea.topAnchor.constraint(equalTo: header.bottomAnchor),
            stackArea.leadingAnchor.constraint(equalTo: leadingAnchor),
            stackArea.trailingAnchor.constraint(equalTo: trailingAnchor),
            stackArea.bottomAnchor.constraint(equalTo: bottomAnchor),

            listArea.topAnchor.constraint(equalTo: header.bottomAnchor),
            listArea.leadingAnchor.constraint(equalTo: leadingAnchor),
            listArea.trailingAnchor.constraint(equalTo: trailingAnchor),
            listArea.bottomAnchor.constraint(equalTo: bottomAnchor),

            highlight.topAnchor.constraint(equalTo: topAnchor, constant: 3),
            highlight.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 3),
            highlight.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -3),
            highlight.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -3),
        ])

        registerForDraggedTypes(ShelfItem.acceptedTypes)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func reload(items: [ShelfItem], expanded: Bool) {
        header.update(count: items.count, expanded: expanded)
        stackArea.isHidden = expanded
        listArea.isHidden = !expanded
        stackArea.reload(items: items)
        if expanded { listArea.reload(items: items) }
    }

    static func roundedMask(radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }

    // MARK: Dropping in

    private func operation(for info: NSDraggingInfo) -> NSDragOperation {
        // Ignore drags that started from this very shelf.
        if let source = info.draggingSource as AnyObject?, source === controller { return [] }
        let mask = info.draggingSourceOperationMask
        if mask.contains(.copy) { return .copy }
        if mask.contains(.generic) { return .generic }
        if mask.contains(.link) { return .link }
        return .copy
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let op = operation(for: sender)
        highlight.isHidden = op.isEmpty
        return op
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        operation(for: sender)
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        highlight.isHidden = true
    }

    override func draggingEnded(_ sender: NSDraggingInfo) {
        highlight.isHidden = true
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        highlight.isHidden = true
        guard let controller, !operation(for: sender).isEmpty else { return false }
        ShelfItem.read(from: sender.draggingPasteboard) { [weak controller] items in
            controller?.add(items)
        }
        return true
    }
}

// MARK: - Header (close · title · list · actions)

final class ShelfHeaderView: NSView {
    let titleLabel = NSTextField(labelWithString: "Shelf")
    let closeButton: IconButton
    let listButton: IconButton
    let menuButton: IconButton

    init(controller: ShelfController) {
        closeButton = IconButton(symbol: "xmark", tip: "Close Shelf", target: controller,
                                 action: #selector(ShelfController.closeAction))
        listButton = IconButton(symbol: "list.bullet", tip: "Show List", target: controller,
                                action: #selector(ShelfController.toggleExpandedAction))
        menuButton = IconButton(symbol: "ellipsis.circle", tip: "Actions", target: controller,
                                action: #selector(ShelfController.showActions(_:)))
        super.init(frame: .zero)

        titleLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        titleLabel.textColor = .secondaryLabelColor
        titleLabel.alignment = .center
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        for v in [closeButton, titleLabel, listButton, menuButton] as [NSView] { addSubview(v) }
        NSLayoutConstraint.activate([
            closeButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            closeButton.centerYAnchor.constraint(equalTo: centerYAnchor),

            menuButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            menuButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            listButton.trailingAnchor.constraint(equalTo: menuButton.leadingAnchor, constant: -2),
            listButton.centerYAnchor.constraint(equalTo: centerYAnchor),

            titleLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            titleLabel.leadingAnchor.constraint(greaterThanOrEqualTo: closeButton.trailingAnchor, constant: 4),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: listButton.leadingAnchor, constant: -4),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func update(count: Int, expanded: Bool) {
        switch count {
        case 0: titleLabel.stringValue = "Shelf"
        case 1: titleLabel.stringValue = "1 item"
        default: titleLabel.stringValue = "\(count) items"
        }
        listButton.setSymbol(expanded ? "square.stack" : "list.bullet")
        listButton.toolTip = expanded ? "Show Stack" : "Show List"
        listButton.isEnabled = count > 0
    }

    // Dragging the header moves the shelf.
    override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        return hit === titleLabel ? self : hit
    }

    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

// MARK: - Compact stack (drag everything out at once)

final class ShelfStackView: NSView {
    weak var controller: ShelfController?

    private let imageViews: [NSImageView] = (0..<3).map { _ in
        let v = NSImageView()
        v.imageScaling = .scaleProportionallyUpOrDown
        v.wantsLayer = true
        let shadow = NSShadow()
        shadow.shadowBlurRadius = 5
        shadow.shadowOffset = NSSize(width: 0, height: -2)
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
        v.shadow = shadow
        return v
    }
    private let nameLabel = NSTextField(labelWithString: "")
    private let badge = NSTextField(labelWithString: "")
    private let emptyIcon = NSImageView()
    private let emptyLabel = NSTextField(labelWithString: "Drop items here")

    private var count = 0
    private var mouseDownEvent: NSEvent?
    private var didDrag = false

    override init(frame: NSRect) {
        super.init(frame: frame)

        imageViews.forEach { addSubview($0) }

        nameLabel.font = .systemFont(ofSize: 11, weight: .medium)
        nameLabel.alignment = .center
        nameLabel.lineBreakMode = .byTruncatingMiddle
        addSubview(nameLabel)

        badge.font = .systemFont(ofSize: 11, weight: .bold)
        badge.textColor = .white
        badge.alignment = .center
        badge.wantsLayer = true
        badge.drawsBackground = true
        badge.backgroundColor = .controlAccentColor
        badge.layer?.cornerRadius = 9
        badge.layer?.masksToBounds = true
        addSubview(badge)

        emptyIcon.image = NSImage(systemSymbolName: "tray.and.arrow.down", accessibilityDescription: nil)
        emptyIcon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 30, weight: .light)
        emptyIcon.contentTintColor = .tertiaryLabelColor
        addSubview(emptyIcon)

        emptyLabel.font = .systemFont(ofSize: 12)
        emptyLabel.textColor = .secondaryLabelColor
        emptyLabel.alignment = .center
        addSubview(emptyLabel)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func reload(items: [ShelfItem]) {
        count = items.count
        let visible = Array(items.suffix(3))   // newest item on top
        for (i, view) in imageViews.enumerated() {
            view.image = i < visible.count ? visible[i].thumbnail : nil
        }
        if let newest = items.last {
            nameLabel.stringValue = items.count == 1 ? newest.title : "\(newest.title)  +\(items.count - 1)"
        } else {
            nameLabel.stringValue = ""
        }
        badge.stringValue = "\(items.count)"
        needsLayout = true
    }

    override func layout() {
        super.layout()
        let b = bounds
        let isEmpty = count == 0

        emptyIcon.isHidden = !isEmpty
        emptyLabel.isHidden = !isEmpty
        nameLabel.isHidden = isEmpty
        badge.isHidden = count < 2

        emptyIcon.frame = NSRect(x: b.midX - 22, y: b.midY - 6, width: 44, height: 40)
        emptyLabel.frame = NSRect(x: 8, y: b.midY - 32, width: b.width - 16, height: 18)

        let side = min(92, b.width - 48)
        let iconRect = NSRect(x: b.midX - side / 2, y: 38, width: side, height: side)
        let visible = min(count, 3)
        let offsets: [CGFloat]
        let rotations: [CGFloat]
        switch visible {
        case 1: offsets = [0]; rotations = [0]
        case 2: offsets = [-8, 6]; rotations = [7, -4]
        default: offsets = [-12, 11, 0]; rotations = [10, -8, 0]
        }

        for (i, view) in imageViews.enumerated() {
            view.isHidden = i >= visible
            guard i < visible else { continue }
            view.frameCenterRotation = 0
            view.frame = iconRect.offsetBy(dx: offsets[i], dy: 0)
            view.frameCenterRotation = rotations[i]
        }

        nameLabel.frame = NSRect(x: 10, y: 12, width: b.width - 20, height: 17)

        let badgeWidth = max(18, badge.intrinsicContentSize.width + 10)
        badge.frame = NSRect(x: iconRect.maxX - badgeWidth / 2 - 2, y: iconRect.maxY - 12,
                             width: badgeWidth, height: 18)
    }

    // The whole area acts as one big drag handle.
    override func hitTest(_ point: NSPoint) -> NSView? {
        frame.contains(point) ? self : nil
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    override func mouseDown(with event: NSEvent) {
        if count == 0 {
            window?.performDrag(with: event)   // empty shelf: drag to move it
            return
        }
        mouseDownEvent = event
        didDrag = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let down = mouseDownEvent, !didDrag, let controller, !controller.items.isEmpty else { return }
        let a = down.locationInWindow, b = event.locationInWindow
        guard hypot(b.x - a.x, b.y - a.y) > 4 else { return }
        didDrag = true
        controller.beginDrag(controller.items, from: self, event: down)
    }

    override func mouseUp(with event: NSEvent) {
        defer { mouseDownEvent = nil }
        guard mouseDownEvent != nil, !didDrag else { return }
        if event.clickCount == 1 { controller?.setExpanded(true) }
    }
}

// MARK: - List mode (drag items out one at a time)

final class ShelfListView: NSScrollView {
    weak var controller: ShelfController?
    private let stack = NSStackView()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        drawsBackground = false
        hasVerticalScroller = true
        autohidesScrollers = true
        borderType = .noBorder

        let document = FlippedView()
        document.translatesAutoresizingMaskIntoConstraints = false
        stack.orientation = .vertical
        stack.alignment = .width
        stack.spacing = 2
        stack.edgeInsets = NSEdgeInsets(top: 2, left: 6, bottom: 8, right: 6)
        stack.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(stack)
        documentView = document

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: document.topAnchor),
            stack.leadingAnchor.constraint(equalTo: document.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: document.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: document.bottomAnchor),
            document.topAnchor.constraint(equalTo: contentView.topAnchor),
            document.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            document.widthAnchor.constraint(equalTo: contentView.widthAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func reload(items: [ShelfItem]) {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for item in items.reversed() {   // newest first
            stack.addArrangedSubview(ShelfRowView(item: item, controller: controller))
        }
    }
}

final class ShelfRowView: NSView {
    let item: ShelfItem
    weak var controller: ShelfController?

    private let iconView = NSImageView()
    private let label = NSTextField(labelWithString: "")
    private var removeButton: IconButton!
    private var tracking: NSTrackingArea?
    private var downEvent: NSEvent?
    private var dragged = false

    init(item: ShelfItem, controller: ShelfController?) {
        self.item = item
        self.controller = controller
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 7

        removeButton = IconButton(symbol: "xmark.circle.fill", tip: "Remove from Shelf",
                                  target: self, action: #selector(removeTapped), size: 20)
        removeButton.alphaValue = 0

        iconView.image = item.thumbnail
        iconView.imageScaling = .scaleProportionallyUpOrDown
        label.stringValue = item.title
        label.font = .systemFont(ofSize: 12)
        label.lineBreakMode = .byTruncatingMiddle
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        toolTip = item.fileURL?.path ?? item.title

        for v in [iconView, label, removeButton!] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 38),
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 30),
            iconView.heightAnchor.constraint(equalToConstant: 30),
            label.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 8),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.trailingAnchor.constraint(lessThanOrEqualTo: removeButton.leadingAnchor, constant: -4),
            removeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            removeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    @objc private func removeTapped() {
        controller?.remove(item)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero,
                                  options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.08).cgColor
        removeButton.alphaValue = 1
    }

    override func mouseExited(with event: NSEvent) {
        layer?.backgroundColor = nil
        removeButton.alphaValue = 0
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let hit = super.hitTest(point) else { return nil }
        return hit === removeButton ? hit : self
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    override func mouseDown(with event: NSEvent) {
        downEvent = event
        dragged = false
        if event.clickCount == 2 { controller?.open(item) }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let down = downEvent, !dragged else { return }
        let a = down.locationInWindow, b = event.locationInWindow
        guard hypot(b.x - a.x, b.y - a.y) > 4 else { return }
        dragged = true
        controller?.beginDrag([item], from: self, event: down)
    }

    override func mouseUp(with event: NSEvent) {
        downEvent = nil
    }
}
