import AppKit
import Carbon.HIToolbox

/// 一组全局快捷键（Carbon keyCode + 修饰键 + 显示文案）。
struct HotKeySpec: Equatable {
    var keyCode: UInt32
    var modifiers: UInt32
    var display: String

    /// 默认：⌥⇧空格
    static let `default` = HotKeySpec(
        keyCode: UInt32(kVK_Space),
        modifiers: UInt32(optionKey) | UInt32(shiftKey),
        display: "⌥⇧空格"
    )
}

/// 全局快捷键（Carbon RegisterEventHotKey，不需要 Accessibility 权限）。
///
/// 改编自 SATF（https://github.com/tran-minh-khoi/SATF）的 HotKeyManager.swift，
/// MIT License · Copyright (c) 2026 Tran Minh Khoi。
/// 快捷键可在设置里自行录制；录制期间会临时挂起（suspended）避免按键触发旧绑定。
final class GlobalHotKey {
    static let shared = GlobalHotKey()

    /// 设置里正在录制新快捷键时挂起注册。
    private var suspended = false

    func setSuspended(_ flag: Bool) {
        guard suspended != flag else { return }
        suspended = flag
        if flag {
            unregister()
            RadialSettings.shared.hotKeyError = nil
        } else {
            reload()
        }
    }

    /// 按下全局快捷键（正在拖文件 → 圆环；没在拖 → 主窗口）。
    var onPress: (() -> Void)?
    /// 圆环打开期间的全局 Esc。
    var onEscape: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var escapeRef: EventHotKeyRef?
    private var handlerInstalled = false
    private let signature = OSType(0x4356_5244)  // 'CVRD'

    func reload() {
        unregister()
        let settings = RadialSettings.shared
        guard settings.hotKeyEnabled, !suspended else {
            settings.hotKeyError = nil
            return
        }
        installHandlerIfNeeded()

        let id = EventHotKeyID(signature: signature, id: 1)
        let hotKey = settings.hotKey
        let status = RegisterEventHotKey(
            hotKey.keyCode,
            hotKey.modifiers,
            id,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        settings.hotKeyError = status == noErr
            ? nil
            : "快捷键 \(hotKey.display) 已被其他 App 占用，换一个试试。"
    }

    /// 只在圆环打开期间接管 Esc，平时不打扰其他 App。
    func setEscapeEnabled(_ enabled: Bool) {
        if let ref = escapeRef {
            UnregisterEventHotKey(ref)
            escapeRef = nil
        }
        guard enabled else { return }
        installHandlerIfNeeded()
        RegisterEventHotKey(
            UInt32(kVK_Escape),
            0,
            EventHotKeyID(signature: signature, id: 2),
            GetApplicationEventTarget(),
            0,
            &escapeRef
        )
    }

    private func unregister() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
    }

    private func installHandlerIfNeeded() {
        guard !handlerInstalled else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ -> OSStatus in
                var key = EventHotKeyID()
                GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &key
                )
                DispatchQueue.main.async {
                    if key.id == 2 {
                        GlobalHotKey.shared.onEscape?()
                    } else {
                        GlobalHotKey.shared.onPress?()
                    }
                }
                return OSStatus(noErr)
            },
            1,
            &spec,
            nil,
            nil
        )
        handlerInstalled = true
    }
}
