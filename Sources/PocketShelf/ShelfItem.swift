import AppKit
import QuickLookThumbnailing
import UniformTypeIdentifiers

/// One thing sitting on a shelf: a file/folder, a piece of text, or a web link.
final class ShelfItem {
    enum Kind {
        case file(URL)
        case text(String)
        case link(URL)
    }

    let id = UUID()
    let kind: Kind
    private(set) var thumbnail: NSImage

    init(_ kind: Kind) {
        self.kind = kind
        self.thumbnail = ShelfItem.defaultIcon(for: kind)
    }

    // MARK: - Pasteboard types we accept on drop

    static let acceptedTypes: [NSPasteboard.PasteboardType] =
        [.fileURL, .URL, .string, .tiff, .png]
        + NSFilePromiseReceiver.readableDraggedTypes.map { NSPasteboard.PasteboardType($0) }

    // MARK: - Display

    var title: String {
        switch kind {
        case .file(let url):
            return FileManager.default.displayName(atPath: url.path)
        case .text(let text):
            let firstLine = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? text
            let trimmed = firstLine.trimmingCharacters(in: .whitespaces)
            return trimmed.count > 60 ? String(trimmed.prefix(60)) + "…" : trimmed
        case .link(let url):
            return url.host ?? url.absoluteString
        }
    }

    var fileURL: URL? {
        if case .file(let url) = kind { return url }
        return nil
    }

    var openableURL: URL? {
        switch kind {
        case .file(let url), .link(let url): return url
        case .text: return nil
        }
    }

    /// What we put on the pasteboard when this item is dragged out / copied.
    var pasteboardWriter: NSPasteboardWriting {
        switch kind {
        case .file(let url), .link(let url): return url as NSURL
        case .text(let text): return text as NSString
        }
    }

    /// What we hand to the share sheet.
    var shareObject: Any {
        switch kind {
        case .file(let url), .link(let url): return url
        case .text(let text): return text
        }
    }

    private static func defaultIcon(for kind: Kind) -> NSImage {
        switch kind {
        case .file(let url):
            return NSWorkspace.shared.icon(forFile: url.path)
        case .text:
            return NSWorkspace.shared.icon(for: .plainText)
        case .link:
            return NSWorkspace.shared.icon(for: .url)
        }
    }

    /// Generate a real Quick Look thumbnail (photos, PDFs, videos…) in the background.
    func loadThumbnail(_ done: @escaping () -> Void) {
        guard case .file(let url) = kind else { return }
        let request = QLThumbnailGenerator.Request(
            fileAt: url,
            size: CGSize(width: 128, height: 128),
            scale: NSScreen.main?.backingScaleFactor ?? 2,
            representationTypes: .thumbnail
        )
        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { [weak self] rep, _ in
            guard let rep else { return }
            DispatchQueue.main.async {
                self?.thumbnail = rep.nsImage
                done()
            }
        }
    }

    // MARK: - Reading from a pasteboard

    /// Reads whatever is on the pasteboard into shelf items. `completion` may be called more than
    /// once (file promises — e.g. from Photos or Mail — arrive asynchronously, one by one).
    static func read(from pasteboard: NSPasteboard, completion: @escaping ([ShelfItem]) -> Void) {
        // 1. Files, folders and URLs
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: nil) as? [URL],
           !urls.isEmpty {
            completion(urls.map { $0.isFileURL ? ShelfItem(.file($0)) : ShelfItem(.link($0)) })
            return
        }

        // 2. File promises (Photos, Mail attachments, some browsers)
        if let promises = pasteboard.readObjects(forClasses: [NSFilePromiseReceiver.self], options: nil)
            as? [NSFilePromiseReceiver], !promises.isEmpty {
            let destination = TempStore.makeDirectory()
            for promise in promises {
                promise.receivePromisedFiles(atDestination: destination, options: [:],
                                             operationQueue: TempStore.promiseQueue) { url, error in
                    guard error == nil else { return }
                    DispatchQueue.main.async { completion([ShelfItem(.file(url))]) }
                }
            }
            return
        }

        // 3. Raw image data (screenshots dragged from previews, images from some apps)
        if let images = pasteboard.readObjects(forClasses: [NSImage.self], options: nil) as? [NSImage],
           !images.isEmpty {
            completion(images.compactMap { TempStore.save(image: $0) }.map { ShelfItem(.file($0)) })
            return
        }

        // 4. Plain text (a web address becomes a link)
        if let strings = pasteboard.readObjects(forClasses: [NSString.self], options: nil) as? [String] {
            let items: [ShelfItem] = strings.compactMap { raw in
                let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { return nil }
                if !text.contains(where: \.isWhitespace),
                   let url = URL(string: text),
                   let scheme = url.scheme?.lowercased(),
                   scheme == "http" || scheme == "https" {
                    return ShelfItem(.link(url))
                }
                return ShelfItem(.text(raw))
            }
            completion(items)
        }
    }
}

/// Scratch space for promised files, dropped images and ZIPs we create.
enum TempStore {
    static let promiseQueue: OperationQueue = {
        let queue = OperationQueue()
        queue.qualityOfService = .userInitiated
        return queue
    }()

    static var root: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("PocketShelf", isDirectory: true)
    }

    static func makeDirectory() -> URL {
        let url = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func save(image: NSImage) -> URL? {
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { return nil }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let url = makeDirectory().appendingPathComponent("Image \(formatter.string(from: Date())).png")
        do {
            try png.write(to: url)
            return url
        } catch {
            return nil
        }
    }

    static func cleanUp() {
        try? FileManager.default.removeItem(at: root)
    }
}

enum FileOps {
    /// Zips the given files/folders into one archive in the temp store.
    static func zip(_ urls: [URL]) -> URL? {
        let fm = FileManager.default
        let work = TempStore.makeDirectory()
        let staging = work.appendingPathComponent("staging", isDirectory: true)
        do {
            try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        } catch {
            return nil
        }

        // Symlink everything into one folder so the archive has a flat, tidy top level.
        // zip follows symlinks by default, so the real contents get archived.
        var names: [String] = []
        for url in urls {
            let name = uniqueName(for: url.lastPathComponent, existing: Set(names))
            names.append(name)
            try? fm.createSymbolicLink(at: staging.appendingPathComponent(name), withDestinationURL: url)
        }

        let base = urls.count == 1 ? urls[0].deletingPathExtension().lastPathComponent : "Archive"
        let output = work.appendingPathComponent("\(base).zip")

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        process.currentDirectoryURL = staging
        process.arguments = ["-r", "-q", output.path] + names
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return nil
        }
        return process.terminationStatus == 0 && fm.fileExists(atPath: output.path) ? output : nil
    }

    static func uniqueName(for name: String, existing: Set<String>) -> String {
        guard existing.contains(name) else { return name }
        let ext = (name as NSString).pathExtension
        let stem = (name as NSString).deletingPathExtension
        var n = 2
        while true {
            let candidate = ext.isEmpty ? "\(stem) \(n)" : "\(stem) \(n).\(ext)"
            if !existing.contains(candidate) { return candidate }
            n += 1
        }
    }

    static func uniqueDestination(for name: String, in folder: URL) -> URL {
        let existing = Set((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [])
        return folder.appendingPathComponent(uniqueName(for: name, existing: existing))
    }
}
