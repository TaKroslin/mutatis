import SwiftUI
import AppKit
import MutatisCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static weak var model: AppModel?
    static weak var mainWindow: NSWindow?

    private let shakeDetector = ShakeDetector()
    private let radial = RadialMenuController()
    private var statusItem: NSStatusItem?
    /// 摇一摇检测在全局鼠标按下时记录，之后对比 drag pasteboard 是否真的装进了文件。
    nonisolated(unsafe) private var dragChangeCountAtMouseDown = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        let env = ProcessInfo.processInfo.environment
        Notifier.shared.configure()
        setupStatusItem()

        shakeDetector.onMouseDown = { [weak self] in
            self?.dragChangeCountAtMouseDown = NSPasteboard(name: .drag).changeCount
        }
        shakeDetector.onShake = { [weak self] in
            Task { @MainActor [weak self] in
                _ = self?.openMenuForDraggedFiles()
            }
        }
        shakeDetector.start()

        GlobalHotKey.shared.onPress = { [weak self] in
            Task { @MainActor [weak self] in self?.handleHotKey() }
        }
        GlobalHotKey.shared.onEscape = { [weak self] in
            Task { @MainActor [weak self] in self?.radial.close() }
        }
        GlobalHotKey.shared.reload()

        // 自检 / 截图入口（仅环境变量驱动）：
        //   MUTATIS_RADIAL_DEMO=文件1:文件2 启动后在指针处打开圆环
        //   MUTATIS_RADIAL_DEMO_SEQ="270,95;60,90" 依次把指针移到这些「角度,半径」
        //   MUTATIS_RADIAL_DEMO_OUT=/tmp/state.json 写出最终状态
        //   MUTATIS_RADIAL_DEMO_SNAPSHOT=/tmp/radial.png 画一张面板快照
        //   MUTATIS_RADIAL_DEMO_CONVERT=1 转换当前悬停目标
        if let shelfDemo = env["MUTATIS_SHELF_DEMO"], !shelfDemo.isEmpty {
            let files = shelfDemo.split(separator: ":").map { URL(fileURLWithPath: String($0)) }
            let point = Self.demoPoint(env["MUTATIS_SHELF_DEMO_POS"]) ?? NSEvent.mouseLocation
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
                ShelfController.shared.open(adding: files, near: point)
            }
        }

        if let demo = env["MUTATIS_RADIAL_DEMO"], !demo.isEmpty {
            let files = demo.split(separator: ":").map { URL(fileURLWithPath: String($0)) }
            let moves: [(Double, Double)] = (env["MUTATIS_RADIAL_DEMO_SEQ"] ?? "")
                .split(separator: ";")
                .compactMap { pair in
                    let parts = pair.split(separator: ",")
                    guard parts.count == 2, let a = Double(parts[0]), let r = Double(parts[1]) else { return nil }
                    return (a, r)
                }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { [weak self] in
                guard let self else { return }
                let point = Self.demoPoint(env["MUTATIS_RADIAL_DEMO_POS"]) ?? NSEvent.mouseLocation
                let opened = self.radial.show(files: files, at: point)
                for (index, move) in moves.enumerated() {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.12 * Double(index + 1)) { [weak self] in
                        self?.radial.debugMovePointer(angleDegrees: move.0, radius: CGFloat(move.1))
                    }
                }
                let settle = 0.12 * Double(moves.count) + 0.6
                DispatchQueue.main.asyncAfter(deadline: .now() + settle) { [weak self] in
                    guard let self else { return }
                    if let out = env["MUTATIS_RADIAL_DEMO_OUT"] {
                        var report = self.radial.debugState()
                        report["opened"] = opened
                        if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) {
                            try? data.write(to: URL(fileURLWithPath: out))
                        }
                    }
                    if let snapshot = env["MUTATIS_RADIAL_DEMO_SNAPSHOT"] {
                        self.radial.debugSnapshot(to: snapshot)
                    }
                    if let perfOut = env["MUTATIS_RADIAL_PERF_OUT"], !perfOut.isEmpty {
                        self.radial.debugRunPerformanceProbe(outputPath: perfOut)
                    } else if env["MUTATIS_RADIAL_DEMO_CONVERT"] != nil {
                        _ = self.radial.debugActivateHoveredTarget()
                    }
                }
            }
        }
    }

    /// 自检 / 截图用的固定位置："x,y"（屏幕坐标，原点左下，与 NSEvent.mouseLocation 一致）。
    private static func demoPoint(_ raw: String?) -> NSPoint? {
        guard let raw else { return nil }
        let parts = raw.split(separator: ",")
        guard parts.count == 2, let x = Double(parts[0]), let y = Double(parts[1]) else { return nil }
        return NSPoint(x: x, y: y)
    }

    // MARK: 摇一摇 / 全局快捷键

    /// 当前正在拖动的文件。开始拖动文件时 Finder 会把文件 URL 写进 drag pasteboard；
    /// 如果它从鼠标按下到现在都没变过，拖的是窗口或文字，不是文件。
    private func draggedFiles() -> [URL]? {
        guard NSEvent.pressedMouseButtons & 1 != 0 else { return nil }
        let pasteboard = NSPasteboard(name: .drag)
        guard pasteboard.changeCount != dragChangeCountAtMouseDown,
              let urls = pasteboard.readObjects(
                forClasses: [NSURL.self],
                options: [.urlReadingFileURLsOnly: true]
              ) as? [URL] else { return nil }
        let files = urls.filter { Format.from(url: $0) != nil }
        return files.isEmpty ? nil : files
    }

    @discardableResult
    private func openMenuForDraggedFiles() -> Bool {
        guard let files = draggedFiles() else { return false }
        let opened = radial.show(files: files, at: NSEvent.mouseLocation)
        if !opened {
            Notifier.shared.info(
                title: "暂无可用的转换格式",
                body: "这些文件目前没有可用目标；Office 转 PDF 需要 LibreOffice，部分格式需要 ffmpeg / ImageMagick / calibre。"
            )
        }
        return opened
    }

    private func handleHotKey() {
        if openMenuForDraggedFiles() { return }
        // 没在拖文件时，和 SATF 一样：⌥⇧空格 打开 / 收起暂存架。
        ShelfController.shared.toggle(near: NSEvent.mouseLocation)
    }

    // MARK: 主窗口

    private func showMainWindow() {
        if let window = AppDelegate.mainWindow ?? NSApp.windows.first(where: { $0.canBecomeMain }) {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: 菜单栏

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        let image = NSImage(systemSymbolName: "arrow.triangle.2.circlepath", accessibilityDescription: "Mutatis")?
            .withSymbolConfiguration(config)
        image?.isTemplate = true
        item.button?.image = image
        item.button?.toolTip = "Mutatis · 拖文件时摇一摇"
        item.menu = makeStatusMenu()
        statusItem = item
    }

    private func makeStatusMenu() -> NSMenu {
        let menu = NSMenu()
        let header = NSMenuItem(title: "Mutatis", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        let hint = NSMenuItem(title: "拖文件时摇一摇，或按全局快捷键；没拖文件时按它开暂存架", action: nil, keyEquivalent: "")
        hint.isEnabled = false
        menu.addItem(hint)
        menu.addItem(.separator())
        let shelf = NSMenuItem(title: "打开 / 收起暂存架", action: #selector(toggleShelf), keyEquivalent: "")
        shelf.target = self
        menu.addItem(shelf)
        let open = NSMenuItem(title: "打开 Mutatis 窗口", action: #selector(openMainWindow), keyEquivalent: "")
        open.target = self
        menu.addItem(open)
        let settings = NSMenuItem(title: "设置…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "退出 Mutatis", action: #selector(quitApp), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        return menu
    }

    @objc private func toggleShelf() { ShelfController.shared.toggle(near: NSEvent.mouseLocation) }

    @objc private func openMainWindow() { showMainWindow() }

    @objc private func openSettings() {
        showMainWindow()
        DispatchQueue.main.async {
            if !NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil) {
                _ = NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
            }
        }
    }

    @objc private func quitApp() { NSApp.terminate(nil) }

    // MARK: 文件打开 / 生命周期

    func application(_ application: NSApplication, open urls: [URL]) {
        Task { @MainActor in
            AppDelegate.model?.add(urls: urls)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // 关掉主窗口后留在菜单栏，摇一摇圆环和全局快捷键仍然可用。
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showMainWindow() }
        return true
    }

    /// 转换进行中退出：用系统 alert 让用户决定，不静默丢弃任务
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let model = AppDelegate.model, model.isConverting else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = "还有文件正在转换"
        alert.informativeText = "退出会取消剩余任务，已完成的文件会保留。"
        alert.addButton(withTitle: "取消转换并退出")
        alert.addButton(withTitle: "继续转换")
        if alert.runModal() == .alertFirstButtonReturn {
            model.cancel()
            return .terminateNow
        }
        return .terminateCancel
    }
}

struct MutatisApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        // 原生窗口：标题栏、红绿灯、缩放全部由系统渲染（不做任何隐藏或自绘）
        Window("Mutatis", id: "main") {
            ContentView()
                .environmentObject(model)
                .background(NativeWindowBridge())
        }
        .defaultSize(width: 760, height: 560)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("添加文件…") { model.chooseFiles() }
                    .keyboardShortcut("o", modifiers: .command)
                Divider()
                Button("清空队列…") { model.confirmingClear = true }
                    .keyboardShortcut("k", modifiers: [.command, .shift])
                    .disabled(model.items.isEmpty || model.isConverting)
            }

            CommandGroup(after: .pasteboard) {
                Button("全选") { model.selectAll() }
                    .keyboardShortcut("a", modifiers: .command)
                Button("移除所选") { model.removeSelected() }
                    .keyboardShortcut(.delete, modifiers: [])
                    .disabled(model.selection.isEmpty || model.isConverting)
                Button("撤销队列操作") { model.undoQueueChange() }
                    .keyboardShortcut("z", modifiers: .command)
                    .disabled(!model.canUndoQueueChange)
            }

            CommandGroup(after: .toolbar) {
                Button("显示/隐藏检查器") { model.toggleInspector() }
                    .keyboardShortcut("i", modifiers: [.command, .option])
                    .disabled(model.items.isEmpty)
                Button("快速查看") { model.quickLookSelection() }
                    .keyboardShortcut(.space, modifiers: [])
                    .disabled(model.items.isEmpty)
            }

            CommandGroup(after: .sidebar) {
                Button(model.completedCount > 0 ? "重新转换" : "开始转换") { model.startConversion() }
                    .keyboardShortcut("r", modifiers: .command)
                    .disabled(!model.canConvert)
                Button("取消转换") { model.cancel() }
                    .keyboardShortcut(".", modifiers: .command)
                    .disabled(!model.isConverting)
            }
        }

        // 原生设置窗口（⌘,），替代原来的 popover
        Settings {
            SettingsView(model: model)
        }
    }
}

/// 不做外观改造，只做三件事：
/// 1) 关掉窗口状态恢复（避免上一版残留尺寸覆盖初始大小）
/// 2) 开发用截图 / 自检
/// 3) 不再触碰任何系统窗口控件（红绿灯、缩放入口保持系统默认）
struct NativeWindowBridge: NSViewRepresentable {
    final class Coordinator { var configured = false }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        configure(view: view, coordinator: context.coordinator, attempt: 0)
        return view
    }

    private func configure(view: NSView, coordinator: Coordinator, attempt: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + (attempt == 0 ? 0 : 0.05)) {
            guard let window = view.window else {
                if attempt < 60 {
                    configure(view: view, coordinator: coordinator, attempt: attempt + 1)
                }
                return
            }
            guard !coordinator.configured else { return }
            coordinator.configured = true

            window.isRestorable = false
            window.setFrameAutosaveName("")
            AppDelegate.mainWindow = window
            window.collectionBehavior.insert(.moveToActiveSpace)
            if window.frame.width < 400 || window.frame.height < 300 {
                window.setContentSize(NSSize(width: 760, height: 560))
                window.center()
            }

            // 验证用：可强制浅色/深色外观
            if let appearance = ProcessInfo.processInfo.environment["MUTATIS_APPEARANCE"] {
                let resolved = NSAppearance(named: appearance == "dark" ? .darkAqua : .aqua)
                NSApp.appearance = resolved
                window.appearance = resolved
            }

            // 验证用：把窗口内容渲染成 PNG
            if let path = ProcessInfo.processInfo.environment["MUTATIS_SNAPSHOT"] {
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                    if let content = window.contentView,
                       let rep = content.bitmapImageRepForCachingDisplay(in: content.bounds) {
                        content.layoutSubtreeIfNeeded()
                        content.displayIfNeeded()
                        content.cacheDisplay(in: content.bounds, to: rep)
                        try? rep.representation(using: .png, properties: [:])?
                            .write(to: URL(fileURLWithPath: path))
                    }
                }
            }

            // 验证用：导出原生环境自检 JSON
            if let path = ProcessInfo.processInfo.environment["MUTATIS_SELF_CHECK"] {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    SelfCheck.dump(window: window, to: path)
                }
            }
        }
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

/// 对照验收清单逐项自检：窗口控件、工具栏、外观、无障碍设置、玻璃 API 可用性
enum SelfCheck {
    static func dump(window: NSWindow, to path: String) {
        let workspace = NSWorkspace.shared
        let buttons: [String: String] = [
            "close": describe(window.standardWindowButton(.closeButton)),
            "miniaturize": describe(window.standardWindowButton(.miniaturizeButton)),
            "zoom": describe(window.standardWindowButton(.zoomButton)),
        ]
        let payload: [String: Any] = [
            "os": ProcessInfo.processInfo.operatingSystemVersionString,
            "window": [
                "title": window.title,
                "styleMask": window.styleMask.rawValue,
                "isRestorable": window.isRestorable,
                "titlebarAppearsTransparent": window.titlebarAppearsTransparent,
                "titleVisibility": window.titleVisibility.rawValue,
                "frame": NSStringFromRect(window.frame),
                "appearance": window.effectiveAppearance.name.rawValue,
                "isResizable": window.styleMask.contains(.resizable),
                "contentMinSize": NSStringFromSize(window.contentMinSize),
                "contentMaxSize": NSStringFromSize(window.contentMaxSize),
            ],
            "menuBar": (NSApp.mainMenu?.items.map { $0.title } ?? []),
            "trafficLights": buttons,
            "toolbar": [
                "hasToolbar": window.toolbar != nil,
                "itemCount": window.toolbar?.items.count ?? 0,
                "itemIds": (window.toolbar?.items.map(\.itemIdentifier.rawValue) ?? []),
            ],
            "accessibility": [
                "reduceTransparency": workspace.accessibilityDisplayShouldReduceTransparency,
                "increaseContrast": workspace.accessibilityDisplayShouldIncreaseContrast,
                "reduceMotion": workspace.accessibilityDisplayShouldReduceMotion,
            ],
            "glassAPIs": glassAPIs(),
        ]
        if let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: URL(fileURLWithPath: path))
        }
    }

    private static func describe(_ button: NSButton?) -> String {
        guard let button else { return "missing" }
        return "present hidden=\(button.isHidden) enabled=\(button.isEnabled) style=\(button.bezelStyle.rawValue)"
    }

    private static func glassAPIs() -> [String: Any] {
        var result: [String: Any] = [:]
        if #available(macOS 26.0, *) {
            result["swiftui.glassEffect"] = true
            result["swiftui.GlassEffectContainer"] = true
            result["appkit.NSGlassEffectView"] = true
            result["appkit.NSGlassEffectContainerView"] = true
        }
        if #available(macOS 27.0, *) {
            result["appkit.effectIsInteractive"] = true
        }
        return result
    }
}
