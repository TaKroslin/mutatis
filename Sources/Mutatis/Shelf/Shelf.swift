import AppKit
import SwiftUI
import UniformTypeIdentifiers
import MutatisCore

// MARK: - 暂存架的数据

/// 暂存架里收集的文件。文件只是引用，不复制也不移动原文件。
@MainActor
final class ShelfModel: ObservableObject {
    @Published var files: [URL] = []
    @Published var selection: Set<URL> = []
    @Published var flash: String?
    /// Shift 连选的起点。
    private var anchor: URL?
    private var flashTask: Task<Void, Never>?

    /// 新加入的排在最前面；已经在架上的文件重新加到最前。
    func add(_ urls: [URL]) {
        var new: [URL] = []
        for url in urls.map({ $0.standardizedFileURL }) where !new.contains(url) {
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            new.append(url)
        }
        guard !new.isEmpty else { return }
        files.removeAll { new.contains($0) }
        files.insert(contentsOf: new, at: 0)
    }

    func remove(_ url: URL) {
        files.removeAll { $0 == url }
        selection.remove(url)
    }

    func removeSelected() {
        guard !selection.isEmpty else { return }
        files.removeAll { selection.contains($0) }
        selection.removeAll()
    }

    func clear() {
        files.removeAll()
        selection.removeAll()
    }

    func selectAll() {
        selection = Set(files)
    }

    /// 单击选中；⌘ 加选 / 取消；Shift 选一段。点已选中的文件保持整组，方便一起拖走。
    func click(_ url: URL, modifiers: NSEvent.ModifierFlags) {
        if modifiers.contains(.command) {
            if selection.contains(url) { selection.remove(url) } else { selection.insert(url) }
        } else if modifiers.contains(.shift),
                  let anchor, let start = files.firstIndex(of: anchor), let end = files.firstIndex(of: url) {
            selection.formUnion(files[min(start, end)...max(start, end)])
        } else if !selection.contains(url) {
            selection = [url]
        }
        anchor = url
    }

    /// 拖一个已选中的文件 = 把整组按架子里的顺序一起拖出去。
    func filesToDrag(startingAt url: URL) -> [URL] {
        selection.contains(url) ? files.filter { selection.contains($0) } : [url]
    }

    func showFlash(_ text: String) {
        flash = text
        flashTask?.cancel()
        flashTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(1500))
            guard !Task.isCancelled else { return }
            if self?.flash == text { self?.flash = nil }
        }
    }

    func load(_ providers: [NSItemProvider]) {
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            _ = provider.loadObject(ofClass: NSURL.self) { [weak self] object, _ in
                guard let url = (object as? NSURL).map({ $0 as URL }), url.isFileURL else { return }
                Task { @MainActor [weak self] in self?.add([url]) }
            }
        }
    }
}

// MARK: - 暂存架的窗口控制器

/// 悬浮的「暂存架」：从不同地方收集文件，再一起拖去目的地。
/// 结构参考 SATF（https://github.com/tran-minh-khoi/SATF）的 Shelf.swift（MIT），按 Mutatis 的界面风格重写。
@MainActor
final class ShelfController {
    static let shared = ShelfController()

    let model = ShelfModel()
    private var panel: FloatingPanel?
    private var host: NSHostingView<ShelfView>?
    private var keyMonitor: Any?

    var isOpen: Bool { panel?.isVisible == true }

    func open(adding files: [URL] = [], near point: NSPoint? = nil) {
        model.add(files)

        let floating: FloatingPanel
        if let existing = panel {
            floating = existing
        } else {
            let host = NSHostingView(rootView: ShelfView(model: model, onClose: { [weak self] in self?.close() }))
            host.wantsLayer = true
            host.layer?.backgroundColor = NSColor.clear.cgColor
            host.layoutSubtreeIfNeeded()
            var size = host.fittingSize
            if size.width < 40 || size.height < 40 {
                size = NSSize(width: 380, height: 420)
            }
            host.frame = NSRect(origin: .zero, size: size)
            let newPanel = FloatingPanel(contentRect: NSRect(origin: .zero, size: size))
            newPanel.contentView = host
            self.panel = newPanel
            self.host = host
            floating = newPanel
        }

        if !floating.isVisible {
            let anchor = point ?? NSEvent.mouseLocation
            let size = floating.frame.size
            var origin = NSPoint(x: anchor.x + 60, y: anchor.y - size.height / 2)
            if let vf = NSScreen.containing(anchor)?.visibleFrame {
                if origin.x + size.width > vf.maxX { origin.x = anchor.x - 60 - size.width }
                origin.x = min(max(origin.x, vf.minX + 8), vf.maxX - size.width - 8)
                origin.y = min(max(origin.y, vf.minY + 8), vf.maxY - size.height - 8)
            }
            floating.setFrameOrigin(origin)
        }
        // 非激活面板可以直接接收按键（Esc / ⌘A / Delete），不把当前 App 切走。
        // 先 orderFrontRegardless：即使 Mutatis 此刻不是前台 App（例如从圆环 / 热键打开），面板也一定露面。
        floating.orderFrontRegardless()
        floating.makeKeyAndOrderFront(nil)
        installKeys()
    }

    func toggle(near point: NSPoint? = nil) {
        if isOpen { close() } else { open(near: point ?? NSEvent.mouseLocation) }
    }

    /// 关掉面板但保留已经收集的文件。
    func close() {
        panel?.orderOut(nil)
    }

    private func installKeys() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let panel = self.panel, event.window === panel else { return event }
            let command = event.modifierFlags.contains(.command)
            switch event.keyCode {
            case 0 where command:   // ⌘A
                self.model.selectAll()
            case 51, 117:           // Delete / Forward Delete
                guard !self.model.selection.isEmpty else { return event }
                self.model.removeSelected()
            case 53:                // Esc
                self.close()
            default:
                return event
            }
            return nil
        }
    }
}

// MARK: - 拖出 / 分享 / 拖动窗口

/// 拖动「暂存架」里一个已选中的文件时，把整组一起拖出去（一次拖多个文件）。
struct FileDragSource<Content: View>: NSViewRepresentable {
    let files: () -> [URL]
    var onClick: ((NSEvent.ModifierFlags) -> Void)? = nil
    var onDoubleClick: (() -> Void)? = nil
    var menu: (() -> NSMenu)? = nil
    @ViewBuilder let content: () -> Content

    func makeNSView(context: Context) -> SourceView {
        let view = SourceView()
        let host = NSHostingView(rootView: content())
        host.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host)
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.topAnchor.constraint(equalTo: view.topAnchor),
            host.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        update(view)
        return view
    }

    func updateNSView(_ view: SourceView, context: Context) {
        update(view)
    }

    private func update(_ view: SourceView) {
        view.files = files
        view.onClick = onClick
        view.onDoubleClick = onDoubleClick
        view.makeMenu = menu
    }

    final class SourceView: NSView, NSDraggingSource {
        var files: () -> [URL] = { [] }
        var onClick: ((NSEvent.ModifierFlags) -> Void)?
        var onDoubleClick: (() -> Void)?
        var makeMenu: (() -> NSMenu)?
        private var downPoint: NSPoint?

        override func hitTest(_ point: NSPoint) -> NSView? {
            frame.contains(point) ? self : nil
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            downPoint = event.locationInWindow
            if event.clickCount == 2 {
                onDoubleClick?()
            } else {
                onClick?(event.modifierFlags)
            }
        }

        override func mouseDragged(with event: NSEvent) {
            guard let start = downPoint,
                  hypot(event.locationInWindow.x - start.x, event.locationInWindow.y - start.y) > 3 else { return }
            downPoint = nil
            let urls = files()
            guard !urls.isEmpty else { return }
            // 一叠稍微错开的图标，和 Finder 里一次拖多个文件一样。
            let items = urls.prefix(64).enumerated().map { index, url -> NSDraggingItem in
                let item = NSDraggingItem(pasteboardWriter: url as NSURL)
                let icon = NSWorkspace.shared.icon(forFile: url.path)
                let local = convert(event.locationInWindow, from: nil)
                let offset = CGFloat(min(index, 4))
                item.setDraggingFrame(
                    NSRect(x: local.x - 24 + offset * 4, y: local.y - 24 - offset * 4, width: 48, height: 48),
                    contents: icon
                )
                return item
            }
            beginDraggingSession(with: Array(items), event: event, source: self)
        }

        override func menu(for event: NSEvent) -> NSMenu? {
            makeMenu?()
        }

        func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
            context == .outsideApplication ? [.copy, .move, .link, .generic] : [.copy, .generic]
        }
    }
}

/// 无边框窗口里用来拖动窗口的空白区域。
struct WindowDragArea: NSViewRepresentable {
    final class DragView: NSView {
        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }

    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

/// 记住一个 NSView，用来给 AppKit 的菜单 / 分享面板当锚点。
final class ViewAnchor {
    weak var view: NSView?
}

struct AnchorView: NSViewRepresentable {
    let anchor: ViewAnchor

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        anchor.view = view
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        anchor.view = nsView
    }
}

/// 系统分享菜单（AirDrop、邮件、信息…），在按钮下方弹出。
enum ShelfShare {
    static func show(_ files: [URL], from view: NSView?) {
        guard !files.isEmpty, let view else {
            NSSound.beep()
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        NSSharingServicePicker(items: files).show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
    }
}

/// NSMenuItem 执行一个闭包。
final class MenuAction: NSMenuItem {
    private let run: () -> Void

    init(_ title: String, _ run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func fire() {
        run()
    }
}
