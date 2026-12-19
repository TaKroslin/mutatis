import AppKit
import MutatisCore
import Combine

/// 只在 MUTATIS_RADIAL_DEBUG 下出现的几何调试图层数据。
struct RadialDebugOverlay: Equatable {
    var safeRegion: [CGPoint]
    var pointer: CGPoint?
    var isProtected: Bool
}

/// 底部信息栏的两行：面包屑 + 说明。
struct RadialFooter: Equatable {
    let breadcrumb: String
    let detail: String
}

/// 圆环的 SwiftUI 状态：把 MutatisCore 里纯逻辑的 `RadialHoverState` 桥接成可观察对象。
@MainActor
final class RadialModel: ObservableObject {
    let files: [URL]
    let plan: RadialPlan
    let geometry: RadialGeometry
    let tools: ToolAvailability
    let preferences: RadialPreferences
    let fileIcon: NSImage

    /// 0 = 无选中；>0 表示外圈目标下标变化后发触感反馈。
    @Published private(set) var expanded: RadialCategory?
    @Published private(set) var hoveredCategory: RadialCategory?
    @Published private(set) var hoveredItemIndex: Int?
    @Published private(set) var debugOverlay: RadialDebugOverlay?
    @Published var status: PanelStatus = .idle

    private(set) var hover: RadialHoverState
    private var lastPointer: CGPoint?

    let isDebug: Bool

    init(
        files: [URL],
        plan: RadialPlan,
        tools: ToolAvailability,
        preferences: RadialPreferences = RadialPreferences(),
        geometry: RadialGeometry = .standard,
        debug: Bool? = nil
    ) {
        self.files = files
        self.plan = plan
        self.tools = tools
        self.preferences = preferences
        self.geometry = geometry
        self.hover = RadialHoverState(plan: plan, geometry: geometry)
        self.fileIcon = NSWorkspace.shared.icon(forFile: files.first?.path ?? "")
        self.isDebug = debug ?? (ProcessInfo.processInfo.environment["MUTATIS_RADIAL_DEBUG"] != nil)
        if isDebug { refreshDebug() }
    }

    // MARK: 派生

    var hoveredItem: RadialItem? { hover.hoveredItem }
    var hoveredGroup: RadialGroup? { hover.hoveredGroup }
    var expandedGroup: RadialGroup? { hover.expandedGroup }
    var groupCount: Int { plan.groups.count }
    var isIdle: Bool { status == .idle }

    /// 松手 / 点击时是否有可以立刻执行的动作（外圈目标，或内圈的复制 / 暂存架）。
    var hasCommittableAction: Bool {
        hoveredItem != nil || (hoveredCategory?.isDirectAction == true && hoveredItemIndex == nil)
    }

    func groupIndex(of category: RadialCategory) -> Int? {
        plan.groups.firstIndex { $0.category == category }
    }

    /// 底部信息栏的两行内容：第一行面包屑（当前在哪一层），第二行说明。
    var footer: RadialFooter {
        switch status {
        case .working(let message):
            return RadialFooter(
                breadcrumb: message.isEmpty ? "正在转换…" : message,
                detail: "本机处理中，不会上传"
            )
        case .done(let message):
            return RadialFooter(breadcrumb: message, detail: "结果已保存，可在右上角提示中查看")
        case .failed(let message):
            return RadialFooter(breadcrumb: message, detail: "原因见右上角提示")
        case .idle:
            break
        }
        if let item = hover.hoveredItem, let category = hoveredCategory {
            return RadialFooter(
                breadcrumb: "\(category.displayName) › \(item.title)",
                detail: plan.detail(for: item, fileCount: files.count, preferences: preferences)
            )
        }
        if let category = hoveredCategory {
            switch category {
            case .copy:
                return RadialFooter(breadcrumb: "复制", detail: "松手复制 \(files.count) 个文件到剪贴板")
            case .shelf:
                return RadialFooter(breadcrumb: "暂存架", detail: "松手放进暂存架，稍后一起拖出去")
            default:
                return RadialFooter(
                    breadcrumb: category.displayName,
                    detail: "向外移到 \(category.displayName) 选项上，松手即执行"
                )
            }
        }
        let name = files.count == 1 ? files[0].lastPathComponent : "\(files.count) 个文件"
        return RadialFooter(breadcrumb: name, detail: "移到小圆球上选择；回到圆心可退回上一层")
    }

    /// 调试 / 日志用的一行摘要；界面实际使用 `footer` 的两行。
    var captionText: String {
        "\(footer.breadcrumb) · \(footer.detail)"
    }

    // MARK: 指针

    func updateHover(_ point: CGPoint) {
        lastPointer = point
        let previous = hover.hoveredItemIndex
        hover.update(pointer: point)
        if hover.hoveredItemIndex != previous, hover.hoveredItemIndex != nil {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
        sync()
    }

    func clearHover() {
        hover.clearHover()
        lastPointer = nil
        sync()
    }

    private func sync() {
        if expanded != hover.expanded { expanded = hover.expanded }
        if hoveredCategory != hover.hoveredCategory { hoveredCategory = hover.hoveredCategory }
        if hoveredItemIndex != hover.hoveredItemIndex { hoveredItemIndex = hover.hoveredItemIndex }
        if isDebug { refreshDebug() }
    }

    private func refreshDebug() {
        guard isDebug else { return }
        let overlay = RadialDebugOverlay(
            safeRegion: hover.safeRegionPolygon(),
            pointer: lastPointer,
            isProtected: lastPointer.map { hover.isProtected($0) } ?? false
        )
        if overlay != debugOverlay { debugOverlay = overlay }
    }
}
