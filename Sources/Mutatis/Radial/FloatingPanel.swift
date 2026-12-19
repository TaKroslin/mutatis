import AppKit

/// 无边框、不抢焦点的悬浮面板。用于圆环和右上角结果提示。
///
/// 改编自 SATF（https://github.com/tran-minh-khoi/SATF）的 Shared.swift / FloatingPanel，
/// MIT License · Copyright (c) 2026 Tran Minh Khoi。
final class FloatingPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        acceptsMouseMovedEvents = true
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// 圆环中央显示的状态。
enum PanelStatus: Equatable {
    case idle
    case working(String)
    case done(String)
    case failed(String)
}

extension NSScreen {
    /// 包含某个屏幕坐标点的屏幕。
    static func containing(_ point: NSPoint) -> NSScreen? {
        screens.first { NSMouseInRect(point, $0.frame, false) } ?? main
    }
}
