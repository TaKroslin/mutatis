import AppKit
import SwiftUI
import MutatisCore

/// 圆环的窗口控制器：创建悬浮面板、监听指针 / 拖放，执行转换 / 编辑 / 复制 / 暂存架。
@MainActor
final class RadialMenuController {
    private let tools: ToolAvailability
    private let converter: Converter

    private var panel: FloatingPanel?
    private var model: RadialModel?
    private var clickMonitor: Any?
    private var keyMonitor: Any?
    private var watch: Timer?
    private var wasMouseDown = false

    var isOpen: Bool { panel != nil }

    private func debugLog(_ message: String) {
        guard let path = ProcessInfo.processInfo.environment["MUTATIS_RADIAL_LOG"], !path.isEmpty else { return }
        let line = "\(Date().timeIntervalSince1970) \(message)\n"
        if let data = line.data(using: .utf8) {
            if let handle = try? FileHandle(forWritingTo: URL(fileURLWithPath: path)) {
                handle.seekToEndOfFile()
                handle.write(data)
                try? handle.close()
            } else {
                try? data.write(to: URL(fileURLWithPath: path))
            }
        }
    }

    init(tools: ToolAvailability = .probe()) {
        self.tools = tools
        self.converter = Converter(tools: tools)
    }

    /// 在指针位置打开圆环。没有任何文件时不弹出并返回 false。
    @discardableResult
    func show(files rawFiles: [URL], at point: NSPoint) -> Bool {
        close()

        let files = rawFiles.filter { FileManager.default.fileExists(atPath: $0.path) }
        guard !files.isEmpty else { return false }
        let preferences = RadialSettings.shared.preferences()
        let plan = RadialPlan.make(urls: files, tools: tools, preferences: preferences)
        guard !plan.isEmpty else { return false }

        let model = RadialModel(
            files: files,
            plan: plan,
            tools: tools,
            preferences: preferences
        )
        let size = model.geometry.panelSize
        debugLog("show files=\(files.count) groups=\(plan.groups.map(\.category.rawValue)) at=\(point)")
        self.model = model

        let root = NSView(frame: NSRect(origin: .zero, size: size))
        root.wantsLayer = true
        root.layer?.backgroundColor = NSColor.clear.cgColor

        let host = NSHostingView(rootView: RadialRootView(model: model))
        host.frame = root.bounds
        host.autoresizingMask = [.width, .height]
        host.wantsLayer = true
        host.layer?.backgroundColor = NSColor.clear.cgColor

        let overlay = RadialInteractionView(model: model)
        let holdForDemo = ProcessInfo.processInfo.environment["MUTATIS_RADIAL_DEMO_HOLD"] != nil
        overlay.ignorePointerEvents = holdForDemo
        overlay.frame = root.bounds
        overlay.autoresizingMask = [.width, .height]
        overlay.onCommit = { [weak self, weak model] in
            guard let self, let model, self.model === model else { return }
            self.commit(model)
        }

        root.addSubview(host)
        root.addSubview(overlay)

        let panel = FloatingPanel(contentRect: NSRect(origin: .zero, size: size))
        panel.contentView = root
        panel.ignoresMouseEvents = false

        // 让圆环中心正好落在指针上；靠近屏幕边缘时整体挪进可见区域。
        let center = model.geometry.center
        var origin = NSPoint(x: point.x - center.x, y: point.y - (size.height - center.y))
        if let vf = NSScreen.containing(point)?.visibleFrame {
            origin.x = min(max(origin.x, vf.minX), vf.maxX - size.width)
            origin.y = min(max(origin.y, vf.minY), vf.maxY - size.height)
        }
        panel.setFrameOrigin(origin)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.10
            panel.animator().alphaValue = 1
        }
        self.panel = panel

        // 自检时可以保持面板不自动关闭（正常使用永远不会设这个环境变量）。
        if !holdForDemo {
            startWatching()
            // 点击圆环以外的地方 → 关闭。
            clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                Task { @MainActor [weak self] in self?.close() }
            }
            // Esc → 关闭（圆环是 key window 时）。
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                if event.keyCode == 53 {
                    Task { @MainActor [weak self] in self?.close() }
                    return nil
                }
                return event
            }
            // 面板不是激活窗口时，Esc 也由全局热键接管（只在圆环打开期间注册）。
            GlobalHotKey.shared.setEscapeEnabled(true)
        }
        debugLog("shown panelFrame=\(panel.frame) hold=\(holdForDemo)")

        return true
    }

    func close() {
        debugLog("close panel=\(panel != nil) modelOpen=\(model != nil)")
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        clickMonitor = nil
        keyMonitor = nil
        watch?.invalidate()
        watch = nil
        GlobalHotKey.shared.setEscapeEnabled(false)
        panel?.orderOut(nil)
        panel = nil
        model?.clearHover()
        model = nil
    }

    // MARK: 自动关闭

    private func startWatching() {
        wasMouseDown = NSEvent.pressedMouseButtons & 1 != 0
        watch = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.tickWatch() }
        }
    }

    private func tickWatch() {
        guard let model, let panel else { return }
        let down = NSEvent.pressedMouseButtons & 1 != 0
        if down != wasMouseDown {
            // 松手的位置在圆环之外 → 用户放弃这次拖放，关闭。
            if !down, model.isIdle, cursorOutsideMenu(panel: panel) {
                close()
                return
            }
        }
        wasMouseDown = down
    }

    private func cursorOutsideMenu(panel: FloatingPanel) -> Bool {
        guard let model else { return true }
        let center = model.geometry.center
        let screenCenter = NSPoint(
            x: panel.frame.minX + center.x,
            y: panel.frame.maxY - center.y
        )
        let mouse = NSEvent.mouseLocation
        return hypot(mouse.x - screenCenter.x, mouse.y - screenCenter.y) > model.geometry.outerLimit
    }

    private func panelCenterOnScreen() -> NSPoint {
        guard let panel, let model else { return NSEvent.mouseLocation }
        return NSPoint(
            x: panel.frame.minX + model.geometry.center.x,
            y: panel.frame.maxY - model.geometry.center.y
        )
    }

    // MARK: 提交（松手 / 点击）

    /// 判断当前悬停的是外圈目标还是内圈的复制 / 暂存架，然后执行。
    private func commit(_ model: RadialModel) {
        guard self.model === model, model.isIdle, model.hasCommittableAction else { return }
        if let item = model.hoveredItem, let category = model.hoveredCategory {
            activate(item, category, model: model)
        } else if let category = model.hoveredCategory, category.isDirectAction {
            performDirect(category, model: model)
        }
    }

    private func activate(_ item: RadialItem, _ category: RadialCategory, model: RadialModel) {
        guard model.isIdle else { return }
        let files = model.files
        let preferences = model.preferences

        switch item.kind {
        case .copy:
            performDirect(.copy, model: model)

        case .shelf:
            performDirect(.shelf, model: model)

        case .convert(let target):
            model.clearHover()
            model.status = .working("正在转换…")
            let converter = self.converter
            Task { @MainActor in
                do {
                    let outcomes = try await converter.convert(
                        urls: files,
                        to: target,
                        options: preferences.conversionOptions(),
                        progress: { finished, total in
                            Task { @MainActor [weak model] in
                                guard let model, case .working = model.status else { return }
                                let clamped = min(max(finished, 1), max(total, 1))
                                model.status = .working("正在转换 \(clamped) / \(max(total, 1))…")
                            }
                        }
                    )
                    let outputs = outcomes.flatMap(\.outputs)
                    guard !outputs.isEmpty else {
                        throw ConversionError.noOutput("没有生成文件，请检查源文件是否可读。")
                    }
                    await completeSuccess(model, outputs: outputs, title: "转换完成")
                } catch {
                    await completeFailure(model, error: error)
                }
            }

        case .edit(let action):
            model.clearHover()
            model.status = .working("正在编辑…")
            Task { @MainActor in
                do {
                    let outputs = try await Task.detached(priority: .userInitiated) {
                        try EditEngine.run(action, files: files, preferences: preferences)
                    }.value
                    guard !outputs.isEmpty else {
                        throw ConversionError.noOutput("没有生成文件。")
                    }
                    await completeSuccess(model, outputs: outputs, title: "编辑完成")
                } catch {
                    await completeFailure(model, error: error)
                }
            }
        }
    }

    // MARK: 复制 / 暂存架

    private func performDirect(_ category: RadialCategory, model: RadialModel) {
        let files = model.files
        switch category {
        case .copy:
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.writeObjects(files.map { $0 as NSURL })
            model.clearHover()
            model.status = .done("已复制")
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(520))
                if self.model === model { self.close() }
                let subtitle: String
                if files.count == 1 {
                    subtitle = "\(files[0].lastPathComponent) · 已放进剪贴板"
                } else {
                    subtitle = "\(files.count) 个文件 · 已放进剪贴板"
                }
                Notifier.shared.done(title: "已复制", body: subtitle)
            }

        case .shelf:
            let center = panelCenterOnScreen()
            model.clearHover()
            model.status = .done("已放入暂存架")
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(300))
                if self.model === model { self.close() }
                ShelfController.shared.open(adding: files, near: center)
            }

        default:
            break
        }
    }

    // MARK: 完成 / 失败

    private func completeSuccess(_ model: RadialModel, outputs: [URL], title: String) async {
        model.status = .done("已完成")
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
        try? await Task.sleep(for: .milliseconds(620))
        if self.model === model { self.close() }
        Notifier.shared.success(title: title, outputs: outputs)
    }

    private func completeFailure(_ model: RadialModel, error: Error) async {
        model.status = .failed("未能完成")
        NSSound.beep()
        try? await Task.sleep(for: .milliseconds(1100))
        if self.model === model { self.close() }
        let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        Notifier.shared.failure("未能完成", message)
    }

    // MARK: 自检辅助（只由环境变量驱动，正常使用不会调用）

    /// 把指针模拟到圆环的某个角度 / 半径上。
    func debugMovePointer(angleDegrees: Double, radius: CGFloat) {
        guard let model else { debugLog("move-no-model"); return }
        let point = model.geometry.point(angleDegrees: CGFloat(angleDegrees), radius: radius)
        model.updateHover(point)
        debugLog("move angle=\(angleDegrees) r=\(radius) -> \(debugState())")
    }

    /// 执行当前悬停 / 指着的目标，走和真实拖放 / 点选完全相同的路径。
    @discardableResult
    func debugActivateHoveredTarget() -> Bool {
        guard let model, model.isIdle, model.hasCommittableAction else { return false }
        commit(model)
        return true
    }

    /// 导出当前圆环状态，便于自动化断言。
    func debugState() -> [String: Any] {
        guard let model else {
            return ["open": false]
        }
        let item = model.hoveredItem
        return [
            "open": true,
            "expanded": model.expanded?.rawValue ?? "",
            "hoveredCategory": model.hoveredCategory?.rawValue ?? "",
            "hoveredIndex": model.hoveredItemIndex ?? -1,
            "hoveredTitle": item?.title ?? "",
            "hoveredFormat": item?.format?.rawValue ?? "",
            "hoveredEdit": item?.editAction?.rawValue ?? "",
            "hoveredKind": item.map { String(describing: $0.kind) } ?? "",
            "caption": model.captionText,
            "debugRegion": model.debugOverlay?.safeRegion.map { [$0.x, $0.y] } ?? [],
            "isProtected": model.debugOverlay?.isProtected ?? false,
            "hotKeyError": RadialSettings.shared.hotKeyError ?? "",
            "shakeEnabled": RadialSettings.shared.shakeEnabled,
        ]
    }

    /// 流畅性自检：以约 33Hz 连续模拟指针在内圈分类 / 外圈格式之间移动，
    /// 同时用 60Hz 定时器量主线程的实际响应间隔（页面渲染卡不卡会直接反映在这里）。
    func debugRunPerformanceProbe(outputPath: String) {
        guard let model else { return }
        let geometry = model.geometry
        var points: [CGPoint] = []
        let count = model.groupCount
        for _ in 0..<2 {
            for index in 0..<count {
                let range = geometry.innerRange(index: index, count: count)
                let mid = (range.start + range.end) / 2
                points.append(geometry.point(angleDegrees: mid, radius: 92))
                let group = model.plan.groups[index]
                if group.category.isDirectAction { continue }
                let arc = geometry.outerArc(categoryIndex: index, categoryCount: count, itemCount: group.items.count)
                let per = arc.span / CGFloat(group.items.count)
                for item in 0..<min(group.items.count, 4) {
                    let angle = arc.start + (CGFloat(item) + 0.5) * per
                    points.append(geometry.point(angleDegrees: angle, radius: 180))
                }
            }
            points.append(geometry.center)
        }

        var ticks: [CFTimeInterval] = []
        var moveIndex = 0
        var mover: Timer?
        var ticker: Timer?

        let finish: () -> Void = {
            mover?.invalidate()
            ticker?.invalidate()
            let gaps = zip(ticks.dropFirst(), ticks).map { ($0 - $1) * 1000 }
            let sorted = gaps.sorted()
            let maxGap = sorted.last ?? 0
            let p95 = sorted.isEmpty ? 0 : sorted[min(sorted.count - 1, Int(Double(sorted.count) * 0.95))]
            let avg = gaps.isEmpty ? 0 : gaps.reduce(0, +) / Double(gaps.count)
            let report: [String: Any] = [
                "moves": points.count,
                "ticks": ticks.count,
                "durationMs": (ticks.last ?? 0) - (ticks.first ?? 0),
                "intervalAvgMs": avg,
                "intervalP95Ms": p95,
                "intervalMaxMs": maxGap,
                "stallsOver20ms": sorted.filter { $0 > 20 }.count,
            ]
            if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) {
                try? data.write(to: URL(fileURLWithPath: outputPath))
            }
        }

        ticker = Timer(timeInterval: 1.0 / 60.0, repeats: true) { _ in
            ticks.append(ProcessInfo.processInfo.systemUptime)
        }
        RunLoop.main.add(ticker!, forMode: .common)

        mover = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] timer in
            Task { @MainActor [weak self] in
                guard let self, let model = self.model else {
                    timer.invalidate()
                    return
                }
                if moveIndex >= points.count {
                    finish()
                    return
                }
                model.updateHover(points[moveIndex])
                moveIndex += 1
            }
        }
        RunLoop.main.add(mover!, forMode: .common)
    }

    /// 把圆环面板的内容画成 PNG（cacheDisplay，只用于检查布局 / 文字；玻璃材质需要看真机屏幕）。
    func debugSnapshot(to path: String) {
        guard let panel, let view = panel.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        view.cacheDisplay(in: view.bounds, to: rep)
        if let data = rep.representation(using: .png, properties: [:]) {
            try? data.write(to: URL(fileURLWithPath: path))
        }
    }
}
