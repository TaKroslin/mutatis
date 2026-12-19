import AppKit

/// 拖动文件时「左右摇一摇」的全局检测。
///
/// 改编自 SATF（https://github.com/tran-minh-khoi/SATF）的 ShakeDetector.swift，
/// MIT License · Copyright (c) 2026 Tran Minh Khoi。
/// 只监听鼠标事件（不监听键盘），因此不需要 Accessibility 权限。
final class ShakeDetector {
    /// 刚按下鼠标左键（用来记录 drag pasteboard 的 changeCount）。
    var onMouseDown: (() -> Void)?
    /// 检测到足够幅度的左右摇动。
    var onShake: (() -> Void)?

    /// 几次换向必须落在这个时间窗里。
    private let window: TimeInterval = 0.9
    private let settings = RadialSettings.shared

    private var mouseDownMonitor: Any?
    private var timer: Timer?
    private var direction = 0
    private var extremeX: CGFloat = 0
    private var reversals: [TimeInterval] = []
    private var firedThisHold = false

    func start() {
        guard mouseDownMonitor == nil else { return }
        mouseDownMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in
            self?.beginTracking()
        }
    }

    func stop() {
        if let monitor = mouseDownMonitor {
            NSEvent.removeMonitor(monitor)
            mouseDownMonitor = nil
        }
        timer?.invalidate()
        timer = nil
    }

    private func beginTracking() {
        onMouseDown?()
        timer?.invalidate()
        timer = nil
        guard settings.shakeEnabled else { return }

        direction = 0
        reversals.removeAll()
        firedThisHold = false
        extremeX = NSEvent.mouseLocation.x

        // 按住鼠标期间约 60Hz 采样指针位置。
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func tick() {
        // 松开鼠标：停止本次检测，下次按下再开始。
        if NSEvent.pressedMouseButtons & 1 == 0 {
            timer?.invalidate()
            timer = nil
            return
        }
        guard !firedThisHold else { return }

        let level = settings.shakeLevel
        let minSwing = ShakeCurve.minSwing(level)
        let x = NSEvent.mouseLocation.x
        let now = ProcessInfo.processInfo.systemUptime
        let dx = x - extremeX

        if direction == 0 {
            if abs(dx) >= minSwing {
                direction = dx > 0 ? 1 : -1
                extremeX = x
            }
            return
        }

        if CGFloat(direction) * dx > 0 {
            // 继续朝同一方向：记录走得最远的点。
            extremeX = x
        } else if abs(dx) >= minSwing {
            // 换方向并且走够了距离：算一次摆动。
            direction = -direction
            extremeX = x
            reversals.append(now)
            reversals.removeAll { now - $0 > window }

            if reversals.count >= ShakeCurve.reversals(level) {
                // 如果设置了「必须按住某个修饰键」，没按住就不算数，但继续累计。
                if let flag = settings.shakeModifier.flag, !NSEvent.modifierFlags.contains(flag) {
                    return
                }
                reversals.removeAll()
                firedThisHold = true
                onShake?()
            }
        }
    }
}
