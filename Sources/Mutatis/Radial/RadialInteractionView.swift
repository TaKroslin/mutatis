import AppKit
import MutatisCore

/// 盖在 SwiftUI 圆环上的 AppKit 视图：接收鼠标移动与文件拖放。
/// 交互结构参考 SATF 的 `RadialInteractionView`（MIT，Copyright (c) 2026 Tran Minh Khoi）。
final class RadialInteractionView: NSView {
    private let model: RadialModel
    /// 松手 / 点击时调用，由 controller 判断当前选中的是格式、编辑动作还是直接动作。
    var onCommit: (() -> Void)?
    /// 自检演示时锁定指针事件，让脚本模拟的悬停状态不被真实鼠标移动覆盖。
    var ignorePointerEvents = false
    private var trackingArea: NSTrackingArea?

    init(model: RadialModel) {
        self.model = model
        super.init(frame: .zero)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    private func hover(_ windowPoint: NSPoint) {
        model.updateHover(convert(windowPoint, from: nil))
    }

    // MARK: 点选模式（拖放结束后，或直接用鼠标点圆环）

    override func mouseMoved(with event: NSEvent) {
        guard !ignorePointerEvents else { return }
        hover(event.locationInWindow)
    }

    override func mouseExited(with event: NSEvent) {
        guard !ignorePointerEvents else { return }
        model.clearHover()
    }

    override func mouseDown(with event: NSEvent) {
        guard !ignorePointerEvents else { return }
        hover(event.locationInWindow)
    }

    override func mouseUp(with event: NSEvent) {
        guard !ignorePointerEvents else { return }
        hover(event.locationInWindow)
        activateIfPossible()
    }

    private func activateIfPossible() {
        guard model.isIdle, model.hasCommittableAction else { return }
        onCommit?()
    }

    // MARK: 拖放模式

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard !ignorePointerEvents else { return [] }
        hover(sender.draggingLocation)
        return .copy
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard !ignorePointerEvents else { return [] }
        hover(sender.draggingLocation)
        return .copy
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        model.clearHover()
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        true
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        // 读取 pasteboard 也顺便让系统把被拖文件的可读权限授予本进程。
        _ = sender.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        )
        hover(sender.draggingLocation)
        guard model.isIdle, model.hasCommittableAction else { return false }
        DispatchQueue.main.async { [weak self] in
            self?.onCommit?()
        }
        return true
    }
}
