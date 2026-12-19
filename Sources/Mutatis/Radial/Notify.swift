import Foundation
import AppKit
import UserNotifications

/// 系统通知（通知中心）：转换完成 / 编辑完成 / 失败 / 已复制 都走 macOS 的通知，
/// 可以从屏幕右上角划走，也可以在通知中心里清掉；点击通知会在访达中显示生成的文件。
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()

    private var configured = false

    private override init() {
        super.init()
    }

    private func debugLog(_ message: String) {
        guard let path = ProcessInfo.processInfo.environment["MUTATIS_RADIAL_LOG"], !path.isEmpty else { return }
        let line = "notify: \(message)\n"
        if let data = line.data(using: .utf8) {
            if let handle = try? FileHandle(forWritingTo: URL(fileURLWithPath: path)) {
                handle.seekToEndOfFile(); handle.write(data); try? handle.close()
            } else {
                try? data.write(to: URL(fileURLWithPath: path))
            }
        }
    }

    /// 设置代理并请求通知权限（首次调用时会弹系统的授权提示）。
    func configure() {
        guard !configured else { return }
        configured = true
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound]) { [weak self] granted, error in
            self?.debugLog("auth granted=\(granted) error=\(String(describing: error))")
        }
    }

    private func post(title: String, body: String, outputs: [URL] = []) {
        configure()
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        if !outputs.isEmpty {
            content.userInfo = ["outputs": outputs.map(\.path)]
        }
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        let log = self.debugLog
        UNUserNotificationCenter.current().add(request) { error in
            log("add title=\(title) error=\(String(describing: error))")
        }
    }

    func success(title: String = "转换完成", outputs: [URL]) {
        guard let first = outputs.first else {
            failure("未能完成", "任务完成了，但没有生成文件。")
            return
        }
        let folder = FileManager.default.displayName(atPath: first.deletingLastPathComponent().path)
        let body: String
        if outputs.count == 1 {
            body = "\(first.lastPathComponent) · 已保存到「\(folder)」"
        } else {
            body = "\(outputs.count) 个文件已保存到「\(folder)」"
        }
        post(title: title, body: body, outputs: outputs)
    }

    func failure(_ title: String = "未能完成", _ message: String) {
        post(title: title, body: message)
    }

    func done(title: String, body: String) {
        post(title: title, body: body)
    }

    func info(title: String, body: String) {
        post(title: title, body: body)
    }

    // MARK: UNUserNotificationCenterDelegate

    /// Mutatis 在前台时也把系统通知横幅显示出来。
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    /// 点击通知：在访达中显示生成的文件。
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
           let paths = response.notification.request.content.userInfo["outputs"] as? [String],
           !paths.isEmpty {
            let urls = paths.map { URL(fileURLWithPath: $0) }
            DispatchQueue.main.async {
                NSWorkspace.shared.activateFileViewerSelecting(urls)
            }
        }
        completionHandler()
    }
}
