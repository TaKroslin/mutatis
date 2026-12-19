import SwiftUI
import AppKit
import Carbon.HIToolbox

/// 设置里的快捷键录制控件：点一下开始录制，按下新的组合键生效，Esc 取消。
struct ShortcutRecorder: View {
    @ObservedObject var settings: RadialSettings
    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 8) {
            Button {
                if recording { stopRecording() } else { startRecording() }
            } label: {
                Text(recording ? "按下新快捷键…" : settings.hotKey.display)
                    .font(.system(.body, design: .monospaced))
                    .frame(minWidth: 104)
                    .padding(.vertical, 3)
                    .padding(.horizontal, 8)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.bordered)
            .help("点击后按下新的组合键（至少带一个 ⌘ / ⌃ / ⌥ / ⇧）；Esc 取消")

            if settings.hotKey != .default {
                Button("恢复默认") {
                    stopRecording()
                    settings.hotKey = .default
                }
                .buttonStyle(.link)
                .font(.caption)
            }
        }
        .onDisappear { stopRecording() }
        .onChange(of: settings.hotKeyEnabled) { _, enabled in
            if !enabled { stopRecording() }
        }
    }

    private func startRecording() {
        guard !recording else { return }
        recording = true
        GlobalHotKey.shared.setSuspended(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])

            // 不带修饰键的 Esc = 取消录制。
            if event.keyCode == 53 && flags.isEmpty {
                stopRecording()
                return nil
            }

            let modifiers = Self.carbonFlags(flags)
            // 至少要有一个修饰键，避免把普通打字键设成全局快捷键。
            guard modifiers != 0 else {
                NSSound.beep()
                return nil
            }

            settings.hotKey = HotKeySpec(
                keyCode: UInt32(event.keyCode),
                modifiers: modifiers,
                display: Self.symbols(flags) + Self.keyName(event)
            )
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
        if recording {
            recording = false
            GlobalHotKey.shared.setSuspended(false)
        }
    }

    static func carbonFlags(_ flags: NSEvent.ModifierFlags) -> UInt32 {
        var result: UInt32 = 0
        if flags.contains(.control) { result |= UInt32(controlKey) }
        if flags.contains(.option) { result |= UInt32(optionKey) }
        if flags.contains(.shift) { result |= UInt32(shiftKey) }
        if flags.contains(.command) { result |= UInt32(cmdKey) }
        return result
    }

    static func symbols(_ flags: NSEvent.ModifierFlags) -> String {
        var text = ""
        if flags.contains(.control) { text += "⌃" }
        if flags.contains(.option) { text += "⌥" }
        if flags.contains(.shift) { text += "⇧" }
        if flags.contains(.command) { text += "⌘" }
        return text
    }

    static func keyName(_ event: NSEvent) -> String {
        let names: [UInt16: String] = [
            49: "空格", 36: "↩", 48: "⇥", 51: "⌫", 117: "⌦",
            123: "←", 124: "→", 125: "↓", 126: "↑",
            122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
            98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
            115: "Home", 119: "End", 116: "Page Up", 121: "Page Down",
        ]
        if let name = names[event.keyCode] { return name }
        return (event.charactersIgnoringModifiers ?? "?").uppercased()
    }
}
