import SwiftUI
import AppKit
import MutatisCore

// MARK: - 配色

/// Mutatis 的墨绿配色：深绿 / 苔绿 / 灰绿，避免荧光绿与大面积彩色。
/// 分类色只用于小图标和激活环等小面积点缀，正文永远用系统语义色保证可读。
enum RadialPalette {
    static let ink = Color(red: 0.055, green: 0.231, blue: 0.180)       // #0E3B2E 墨绿
    static let moss = Color(red: 0.184, green: 0.420, blue: 0.306)      // #2F6B4E 苔绿
    static let sage = Color(red: 0.525, green: 0.659, blue: 0.584)      // #86A895 灰绿
    /// 图标 / 强调文字用的绿色。
    static let accent = Color(red: 0.10, green: 0.42, blue: 0.30)

    static func tint(_ category: RadialCategory) -> Color {
        switch category {
        case .image: return Color(red: 0.24, green: 0.52, blue: 0.37)
        case .document: return Color(red: 0.22, green: 0.46, blue: 0.50)
        case .audio: return Color(red: 0.42, green: 0.56, blue: 0.30)
        case .video: return Color(red: 0.20, green: 0.45, blue: 0.43)
        case .ebook: return Color(red: 0.48, green: 0.51, blue: 0.28)
        case .edit: return Color(red: 0.50, green: 0.56, blue: 0.28)
        case .copy: return Color(red: 0.22, green: 0.46, blue: 0.51)
        case .shelf: return Color(red: 0.29, green: 0.50, blue: 0.35)
        }
    }
}

// MARK: - 小圆球

/// 一颗小圆球的几何（圆心 + 半径）。
struct Orb: Equatable {
    let id: String
    let center: CGPoint
    let radius: CGFloat
}

/// 把所有小圆球合并成一个 Shape：这样整圈小圆球的玻璃只用一个 `glassEffect` 就能画出来。
/// 球与球之间没有玻璃（桌面从缝隙里透出来），所以它们看起来是一颗颗悬浮的小球。
struct OrbFieldShape: Shape {
    let orbs: [Orb]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for orb in orbs {
            path.addEllipse(in: CGRect(
                x: orb.center.x - orb.radius,
                y: orb.center.y - orb.radius,
                width: orb.radius * 2,
                height: orb.radius * 2
            ))
        }
        return path
    }
}

/// 共享的玻璃球面：真正的 Liquid Glass。`interactive()` 让玻璃球在被指到 / 按下时带系统自带的回应。
struct OrbGlassLayer: View {
    let orbs: [Orb]

    var body: some View {
        let shape = OrbFieldShape(orbs: orbs)
        shape
            .fill(Color.clear)
            .glassEffect(.regular.tint(RadialPalette.ink.opacity(0.16)), in: shape)
            .shadow(color: .black.opacity(0.22), radius: 9, y: 5)
            .allowsHitTesting(false)
    }
}

// MARK: - 内圈小圆球：分类

struct InnerOrbView: View {
    let group: RadialGroup
    let center: CGPoint
    let radius: CGFloat
    let hovered: Bool
    let active: Bool
    let reduceMotion: Bool

    var body: some View {
        let diameter = radius * 2

        ZStack {
            // 悬停 / 激活时用矢量填色盖住玻璃球；玻璃层本身不动，不会触发材质重算。
            if hovered {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [RadialPalette.ink, RadialPalette.moss],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: diameter, height: diameter)
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.28), lineWidth: 0.8))
                    .shadow(color: .black.opacity(0.26), radius: 8, y: 3)
                    .transition(.opacity)
            }

            if active && !hovered {
                Circle()
                    .strokeBorder(RadialPalette.tint(group.category).opacity(0.95), lineWidth: 1.8)
                    .frame(width: diameter + 5, height: diameter + 5)
            }

            if !hovered {
                // 一层很薄的窗色打底 + 分类色：背景再花，球里的字也读得清；同时保留玻璃的透感。
                Circle()
                    .fill(Color(nsColor: .windowBackgroundColor).opacity(0.38))
                    .frame(width: diameter, height: diameter)
                Circle()
                    .fill(RadialPalette.tint(group.category).opacity(0.10))
                    .frame(width: diameter, height: diameter)
                // 球面边缘的细亮线 + 左上角高光：玻珠的“球感”。
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.58), .white.opacity(0.06), .white.opacity(0.24)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
                    .frame(width: diameter, height: diameter)
                Ellipse()
                    .fill(Color.white.opacity(0.20))
                    .frame(width: diameter * 0.44, height: diameter * 0.17)
                    .blur(radius: 2.5)
                    .offset(x: -diameter * 0.13, y: -diameter * 0.27)
            }

            VStack(spacing: 2) {
                Image(systemName: group.category.symbolName)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(hovered ? Color.white : RadialPalette.tint(group.category))
                Text(group.category.displayName)
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                    .multilineTextAlignment(.center)
                    .frame(width: diameter * 0.74)
            }
            .foregroundStyle(hovered ? Color.white : Color.primary.opacity(active ? 1 : 0.84))
        }
        .frame(width: diameter, height: diameter)
        .scaleEffect(hovered && !reduceMotion ? 1.08 : 1)
        .position(center)
        // 玻璃珠被点到的 Q 弹回应：欠阻尼弹簧会轻轻压过头再回弹。
        .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.55), value: hovered)
        .animation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.62), value: active)
        .zIndex(hovered ? 2 : 0)
    }
}

// MARK: - 外圈小圆球：格式 / 动作

struct OuterOrbView: View {
    let title: String
    let center: CGPoint
    let radius: CGFloat
    let fontSize: CGFloat
    let tint: Color
    let hovered: Bool
    let reduceMotion: Bool

    var body: some View {
        let diameter = radius * 2

        ZStack {
            if hovered {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [RadialPalette.ink, RadialPalette.moss],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: diameter, height: diameter)
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.28), lineWidth: 0.8))
                    .shadow(color: .black.opacity(0.26), radius: 8, y: 3)
                    .transition(.opacity)
            }

            if !hovered {
                // 窗色打底保证对比度 + 一点当前分类的颜色；玻璃与高光仍然透出来。
                Circle()
                    .fill(Color(nsColor: .windowBackgroundColor).opacity(0.40))
                    .frame(width: diameter, height: diameter)
                Circle()
                    .fill(tint.opacity(0.07))
                    .frame(width: diameter, height: diameter)
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.58), .white.opacity(0.06), .white.opacity(0.24)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
                    .frame(width: diameter, height: diameter)
                Ellipse()
                    .fill(Color.white.opacity(0.20))
                    .frame(width: diameter * 0.44, height: diameter * 0.17)
                    .blur(radius: 2.5)
                    .offset(x: -diameter * 0.13, y: -diameter * 0.27)
            }

            Text(title)
                .font(.system(size: fontSize, weight: .semibold, design: .monospaced))
                .tracking(0.2)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.72)
                .frame(width: diameter * 0.76)
                .foregroundStyle(hovered ? Color.white : Color.primary.opacity(0.90))
        }
        .frame(width: diameter, height: diameter)
        .scaleEffect(hovered && !reduceMotion ? 1.08 : 1)
        .position(center)
        // 和分类球同样：欠阻尼弹簧，Q 弹回弹。
        .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.55), value: hovered)
        .zIndex(hovered ? 2 : 0)
    }
}

// MARK: - 外圈层级（当前分类的目标小圆球）

/// 第二层的所有目标小圆球。单独做成一个有状态的视图：
/// 第一次被插入时先以 18% 隐藏，再在 onAppear 里变成 shown=true —— 这样
/// 「选中分类 → 这一层从中心 Q 弹长出来」的动画在**每一次**进入层级时都会播放，
/// 不会因为视图是刚好新插入的而直接以最终状态出现（动画“消失”）。
struct OuterLevelView: View {
    let geometry: RadialGeometry
    let group: RadialGroup
    let index: Int
    let groupCount: Int
    let hoveredCategory: RadialCategory?
    let hoveredItemIndex: Int?
    let visible: Bool
    let reduceMotion: Bool
    let centerAnchor: UnitPoint

    @State private var shown = false

    private struct Placement: Identifiable {
        let item: RadialItem
        let index: Int
        let center: CGPoint
        let radius: CGFloat
        var id: Int { index }
    }

    private var placements: [Placement] {
        let count = group.items.count
        guard count > 0 else { return [] }
        let ringRadius = (geometry.outerFrom + geometry.outerTo) / 2
        // 目标多（≥10）时球略小一点，圈不会挤。
        let radius: CGFloat = count > 10 ? 29 : (count > 8 ? 31 : 33)
        return group.items.enumerated().map { itemIndex, item in
            let range = geometry.outerRange(
                categoryIndex: index,
                categoryCount: groupCount,
                itemCount: count,
                itemIndex: itemIndex
            )
            let mid = (range.start + range.end) / 2
            return Placement(
                item: item,
                index: itemIndex,
                center: geometry.point(angleDegrees: mid, radius: ringRadius),
                radius: radius
            )
        }
    }

    var body: some View {
        let tiles = placements
        let orbs = tiles.map {
            Orb(id: "outer-\(group.category.rawValue)-\($0.index)", center: $0.center, radius: $0.radius)
        }
        let count = group.items.count
        let fontSize: CGFloat = count > 10 ? 9.5 : (count > 8 ? 10 : 11)
        let hoveredIndex = hoveredCategory == group.category ? hoveredItemIndex : nil

        ZStack(alignment: .topLeading) {
            OrbGlassLayer(orbs: orbs)
            ForEach(tiles) { placement in
                OuterOrbView(
                    title: placement.item.title,
                    center: placement.center,
                    radius: placement.radius,
                    fontSize: fontSize,
                    tint: RadialPalette.tint(group.category),
                    hovered: hoveredIndex == placement.index,
                    reduceMotion: reduceMotion
                )
            }
        }
        .frame(width: geometry.panelSize.width, height: geometry.panelSize.height, alignment: .topLeading)
        .scaleEffect(shown ? 1 : 0.18, anchor: centerAnchor)
        .opacity(shown ? 1 : 0)
        .animation(
            reduceMotion ? .easeOut(duration: 0.12)
                         : (shown ? .spring(response: 0.48, dampingFraction: 0.55).delay(0.09)
                                  : .easeIn(duration: 0.15)),
            value: shown
        )
        .onAppear {
            // 关键：新插入的视图初始 shown=false；onAppear 改成 true 才会触发从 0.18 到 1 的弹簧动画。
            shown = visible
        }
        .onChange(of: visible) { _, newValue in
            shown = newValue
        }
    }
}

// MARK: - 根视图

struct RadialRootView: View {
    @ObservedObject var model: RadialModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    private var geometry: RadialGeometry { model.geometry }

    private var centerAnchor: UnitPoint {
        UnitPoint(
            x: geometry.center.x / geometry.panelSize.width,
            y: geometry.center.y / geometry.panelSize.height
        )
    }

    // MARK: 小圆球的位置

    private struct InnerPlacement: Identifiable {
        let group: RadialGroup
        let index: Int
        let center: CGPoint
        let radius: CGFloat
        var id: String { group.id }
    }

    private var innerPlacements: [InnerPlacement] {
        let count = model.groupCount
        guard count > 0 else { return [] }
        let ringRadius = (geometry.innerFrom + geometry.innerTo) / 2
        // 分类多（最多 8 个）时球略小一点，圈不会挤。
        let radius: CGFloat = count >= 7 ? 25 : 27
        return model.plan.groups.enumerated().map { index, group in
            let mid = geometry.innerMid(index: index, count: count)
            return InnerPlacement(
                group: group,
                index: index,
                center: geometry.point(angleDegrees: mid, radius: ringRadius),
                radius: radius
            )
        }
    }

    private var innerOrbs: [Orb] {
        innerPlacements.map { Orb(id: "inner-\($0.group.id)", center: $0.center, radius: $0.radius) }
    }

    /// 是否已经进入下一层级（正在看当前分类的目标小圆球）。
    /// 指针在圆心（死区）时 hoveredCategory 为 nil → 回到分类球层级。
    private var targetsVisible: Bool {
        guard let expanded = model.expanded, !expanded.isDirectAction else { return false }
        return model.hoveredCategory != nil
    }

    // MARK: Body

    var body: some View {
        let showTargets = targetsVisible
        let bounce = Animation.spring(response: 0.48, dampingFraction: 0.55)
        let shrink = Animation.easeIn(duration: 0.15)

        ZStack(alignment: .topLeading) {
            // ── 第 1 层：分类小圆球 ─────────────────────────────────────
            // 选中分类后，这一层整圈缩小 + 淡出；回到圆心时再 Q 弹放大回来。
            ZStack(alignment: .topLeading) {
                OrbGlassLayer(orbs: innerOrbs)
                ForEach(innerPlacements) { placement in
                    let hovered = model.hoveredCategory == placement.group.category && model.hoveredItemIndex == nil
                    let active = model.expanded == placement.group.category
                    InnerOrbView(
                        group: placement.group,
                        center: placement.center,
                        radius: placement.radius,
                        hovered: hovered,
                        active: active,
                        reduceMotion: reduceMotion
                    )
                }
            }
            .frame(width: geometry.panelSize.width, height: geometry.panelSize.height, alignment: .topLeading)
            .scaleEffect(showTargets ? 0.18 : 1, anchor: centerAnchor)
            .opacity(showTargets ? 0 : 1)
            .animation(
                reduceMotion ? .easeOut(duration: 0.12)
                             : (showTargets ? shrink : bounce.delay(0.08)),
                value: showTargets
            )

            // ── 第 2 层：当前分类的目标小圆球 ───────────────────────────
            // 分类层先缩小，这一层再延迟一点点、带一点回弹地从中心“长出来”。
            if let expanded = model.expanded, !expanded.isDirectAction,
               let index = model.groupIndex(of: expanded) {
                OuterLevelView(
                    geometry: geometry,
                    group: model.plan.groups[index],
                    index: index,
                    groupCount: model.groupCount,
                    hoveredCategory: model.hoveredCategory,
                    hoveredItemIndex: model.hoveredItemIndex,
                    visible: showTargets,
                    reduceMotion: reduceMotion,
                    centerAnchor: centerAnchor
                )
                .id(expanded.rawValue)   // 换分类时重新入场，同样 Q 弹
            }

            hub


            if let overlay = model.debugOverlay {
                debugLayer(overlay)
            }
        }
        .frame(width: geometry.panelSize.width, height: geometry.panelSize.height, alignment: .topLeading)
        .background(Color.clear)
        .opacity(appeared ? 1 : 0)
        .scaleEffect(appeared ? 1 : (reduceMotion ? 1 : 0.88), anchor: centerAnchor)
        .onAppear {
            if reduceMotion {
                appeared = true
            } else {
                withAnimation(.spring(response: 0.44, dampingFraction: 0.60)) { appeared = true }
            }
        }
    }

    // MARK: 中心 Hub（圆角方形玻璃，呼应 Mutatis 的 squircle 图标）

    private var hub: some View {
        let side: CGFloat = geometry.coreRadius * 2
        let hubShape = RoundedRectangle(cornerRadius: 28, style: .continuous)

        return ZStack {
            hubShape
                .fill(Color.clear)
                .frame(width: side, height: side)
                .glassEffect(
                    .regular.tint(RadialPalette.ink.opacity(0.22)),
                    in: hubShape
                )
                .shadow(color: .black.opacity(0.18), radius: 12, y: 4)

            // 一层很薄的窗色打底：让中心图标不被夸张的背景折射干扰，玻璃质感仍在边缘与高光里。
            hubShape
                .fill(Color(nsColor: .windowBackgroundColor).opacity(0.46))
                .frame(width: side, height: side)
                .allowsHitTesting(false)

            centerContent
                .animation(
                    reduceMotion ? .easeOut(duration: 0.12) : .spring(response: 0.30, dampingFraction: 0.66),
                    value: statusKey
                )
        }
        .frame(width: side, height: side)
        .position(geometry.center)
    }

    private var statusKey: Int {
        switch model.status {
        case .idle: return 0
        case .working: return 1
        case .done: return 2
        case .failed: return 3
        }
    }

    private var typeMicroLabel: String {
        if model.files.count > 1 { return "×\(model.files.count)" }
        let ext = model.files.first?.pathExtension.uppercased() ?? ""
        return ext.isEmpty ? "FILE" : ext
    }

    @ViewBuilder
    private var centerContent: some View {
        switch model.status {
        case .idle:
            VStack(spacing: 1) {
                Image(nsImage: model.fileIcon)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 42, height: 42)
                Text(typeMicroLabel)
                    .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                    .tracking(0.9)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .transition(.scale(scale: 0.75).combined(with: .opacity))
        case .working:
            ProgressView()
                .controlSize(.regular)
                .tint(RadialPalette.moss)
                .transition(.scale(scale: 0.75).combined(with: .opacity))
        case .done:
            Image(systemName: "checkmark")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(Circle().fill(RadialPalette.moss))
                .transition(.scale(scale: 0.4).combined(with: .opacity))
        case .failed:
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 26))
                .foregroundStyle(.orange)
                .transition(.scale(scale: 0.5).combined(with: .opacity))
        }
    }

    // MARK: 安全三角区调试层（仅 MUTATIS_RADIAL_DEBUG=1）

    private func debugLayer(_ overlay: RadialDebugOverlay) -> some View {
        ZStack(alignment: .topLeading) {
            if overlay.safeRegion.count >= 3 {
                let region = overlay.safeRegion
                Path { path in
                    path.move(to: region[0])
                    for point in region.dropFirst() { path.addLine(to: point) }
                    path.closeSubpath()
                }
                .fill(Color.green.opacity(0.12))

                Path { path in
                    path.move(to: region[0])
                    for point in region.dropFirst() { path.addLine(to: point) }
                    path.closeSubpath()
                }
                .stroke(Color.green.opacity(0.85), style: StrokeStyle(lineWidth: 1.1, dash: [5, 3]))

                let mid = region[region.count / 2]
                Text("安全三角区")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.green)
                    .position(x: (region[0].x + mid.x * 3) / 4, y: (region[0].y + mid.y * 3) / 4)
            }
            if let pointer = overlay.pointer {
                Circle()
                    .fill(overlay.isProtected ? Color.green : Color.orange)
                    .frame(width: 10, height: 10)
                    .position(pointer)
            }
        }
        .frame(width: geometry.panelSize.width, height: geometry.panelSize.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }
}
