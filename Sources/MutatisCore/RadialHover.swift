import Foundation
import CoreGraphics

// MARK: - 圆环几何

/// 圆环的尺寸。角度约定：0° 指向右，顺时针增大（屏幕坐标 y 向下）。
/// 第一个分类的圆心正对上方（270°）。
public struct RadialGeometry: Sendable, Equatable {
    public var panelSize: CGSize
    public var center: CGPoint
    /// 中心文件图标盘的半径
    public var coreRadius: CGFloat
    public var innerFrom: CGFloat
    public var innerTo: CGFloat
    public var outerFrom: CGFloat
    public var outerTo: CGFloat
    /// 指针离开这个半径就认为离开了菜单
    public var outerLimit: CGFloat
    /// 光标在这个半径内不选中任何东西
    public var deadRadius: CGFloat
    /// 外圈判定向缝隙里多宽一点，避免在 130–138 的窄缝里丢选中
    public var bandTolerance: CGFloat
    /// 安全三角区的两个外角比外圈再多伸出去多少
    public var safeTrianglePad: CGFloat
    /// 外圈每个目标至少占用的角度；放不下就多占，最多一整圈
    public var minItemArc: CGFloat
    /// 底部说明胶囊的中心 y
    public var captionY: CGFloat

    public init(
        panelSize: CGSize,
        center: CGPoint,
        coreRadius: CGFloat,
        innerFrom: CGFloat,
        innerTo: CGFloat,
        outerFrom: CGFloat,
        outerTo: CGFloat,
        outerLimit: CGFloat,
        deadRadius: CGFloat,
        bandTolerance: CGFloat,
        safeTrianglePad: CGFloat,
        minItemArc: CGFloat,
        captionY: CGFloat
    ) {
        self.panelSize = panelSize
        self.center = center
        self.coreRadius = coreRadius
        self.innerFrom = innerFrom
        self.innerTo = innerTo
        self.outerFrom = outerFrom
        self.outerTo = outerTo
        self.outerLimit = outerLimit
        self.deadRadius = deadRadius
        self.bandTolerance = bandTolerance
        self.safeTrianglePad = safeTrianglePad
        self.minItemArc = minItemArc
        self.captionY = captionY
    }

    public static let standard = RadialGeometry(
        panelSize: CGSize(width: 500, height: 520),
        center: CGPoint(x: 250, y: 258),
        // 中心 Hub 是 104×104 的圆角方形（coreRadius 是半宽）；内圈更窄更轻，外圈给足空间。
        coreRadius: 52,
        innerFrom: 66,
        innerTo: 118,
        outerFrom: 130,
        outerTo: 212,
        outerLimit: 244,
        deadRadius: 46,
        bandTolerance: 4,
        safeTrianglePad: 10,
        minItemArc: 34,
        // 1.3 起圆环不再显示底部 tips 方框；captionY 仅为旧几何字段保留（界面不使用）。
        captionY: 490
    )

    // MARK: 极坐标

    public func point(angleDegrees: CGFloat, radius: CGFloat) -> CGPoint {
        let a = angleDegrees * .pi / 180
        return CGPoint(x: center.x + cos(a) * radius, y: center.y + sin(a) * radius)
    }

    public func polar(_ point: CGPoint) -> (radius: CGFloat, angle: CGFloat) {
        let dx = point.x - center.x
        let dy = point.y - center.y
        let radius = hypot(dx, dy)
        var angle = atan2(dy, dx) * 180 / .pi
        if angle < 0 { angle += 360 }
        return (radius, angle)
    }

    // MARK: 分片角度

    /// 内圈各分类等分整圈，第 0 个分类的中心正对上方。
    public func innerRange(index: Int, count: Int) -> (start: CGFloat, end: CGFloat) {
        guard count > 0 else { return (0, 0) }
        let span = 360 / CGFloat(count)
        let start = 270 - span / 2 + CGFloat(index) * span
        return (start, start + span)
    }

    public func innerMid(index: Int, count: Int) -> CGFloat {
        guard count > 0 else { return 270 }
        return 270 + CGFloat(index) * 360 / CGFloat(count)
    }

    /// 某个分类的外圈子菜单覆盖的圆弧：以该分类中心为中心，至少和它的内圈一样宽，
    /// 目标多时变宽；永远不会超出整圈。
    public func outerArc(categoryIndex: Int, categoryCount: Int, itemCount: Int) -> (start: CGFloat, span: CGFloat) {
        guard categoryCount > 0, itemCount > 0 else { return (0, 0) }
        let innerSpan = 360 / CGFloat(categoryCount)
        let mid = innerMid(index: categoryIndex, count: categoryCount)
        let span = min(360, max(innerSpan, CGFloat(itemCount) * minItemArc))
        // 占满整圈时从分类自己的中心角开始排（通常就是正上方），让头几个常用格式先出现在最上方。
        if span >= 360 { return (mid, 360) }
        return (mid - span / 2, span)
    }

    public func outerRange(
        categoryIndex: Int,
        categoryCount: Int,
        itemCount: Int,
        itemIndex: Int
    ) -> (start: CGFloat, end: CGFloat) {
        guard itemCount > 0 else { return (0, 0) }
        let arc = outerArc(categoryIndex: categoryIndex, categoryCount: categoryCount, itemCount: itemCount)
        let per = arc.span / CGFloat(itemCount)
        let start = arc.start + CGFloat(itemIndex) * per
        return (start, start + per)
    }
}

// MARK: - 悬停状态机

/// 圆环的悬停状态机（纯逻辑，可单测）。
///
/// **安全三角区（safe triangle）**：指针所在的内圈分片是「母项」，它的外圈子菜单两端是
/// 两个「外角」。由指针位置和两个外角围成的三角形就是安全区——从母项斜着移向外圈时，
/// 就算路径经过了别的内圈分类，只要还在三角形里，就继续保持原来的分类展开，不误切。
/// 外圈分片之间另有角度滞回（指针要越过边界约 4pt 才换选），避免手抖导致选中来回跳。
public struct RadialHoverState: Sendable {
    public let plan: RadialPlan
    public let geometry: RadialGeometry

    /// 当前正在外圈展示目标的分类。
    public private(set) var expanded: RadialCategory?
    /// 指针当前所在的分类（内圈分片或外圈子菜单所属分类）。
    public private(set) var hoveredCategory: RadialCategory?
    /// 指针当前在外圈选中的目标下标。
    public private(set) var hoveredItemIndex: Int?
    /// 记录安全三角区顶点的指针位置（进入/停留在母项分片内时持续刷新）。
    public private(set) var anchor: CGPoint?

    public init(plan: RadialPlan, geometry: RadialGeometry = .standard) {
        self.plan = plan
        self.geometry = geometry
    }

    // MARK: 派生

    public var groupCount: Int { plan.groups.count }

    public var expandedIndex: Int? {
        guard let expanded else { return nil }
        return groupIndex(expanded)
    }

    public var expandedGroup: RadialGroup? {
        guard let index = expandedIndex else { return nil }
        return plan.groups[index]
    }

    public var hoveredGroup: RadialGroup? {
        guard let hoveredCategory else { return nil }
        return plan.groups.first { $0.category == hoveredCategory }
    }

    public var hoveredItem: RadialItem? {
        guard let group = hoveredGroup, let index = hoveredItemIndex, index < group.items.count else { return nil }
        return group.items[index]
    }

    public func groupIndex(_ category: RadialCategory) -> Int? {
        plan.groups.firstIndex { $0.category == category }
    }

    // MARK: 几何查询

    /// 指针角度落在哪个内圈分类里（与半径无关）。
    public func category(atAngle angle: CGFloat) -> RadialCategory? {
        let count = plan.groups.count
        guard count > 0 else { return nil }
        let span = 360 / CGFloat(count)
        var offset = angle - (270 - span / 2)
        offset = offset.truncatingRemainder(dividingBy: 360)
        if offset < 0 { offset += 360 }
        let index = min(max(Int(offset / span), 0), count - 1)
        return plan.groups[index].category
    }

    private struct SafeFan {
        let anchor: CGPoint
        let start: CGFloat
        let span: CGFloat
        let radius: CGFloat
    }

    private func safeFan() -> SafeFan? {
        guard let anchor,
              let active = expanded,
              let index = groupIndex(active) else { return nil }
        let group = plan.groups[index]
        let count = plan.groups.count
        let arc = geometry.outerArc(categoryIndex: index, categoryCount: count, itemCount: group.items.count)
        return SafeFan(
            anchor: anchor,
            start: arc.start,
            span: arc.span,
            radius: geometry.outerTo + geometry.safeTrianglePad
        )
    }

    /// 安全三角区的两个外角（顶点是 `anchor`）。外圈整圈时返回外弧上相隔 180° 的两个采样点，仅用于调试显示。
    public func safeTriangle() -> (a: CGPoint, b: CGPoint, c: CGPoint)? {
        guard let fan = safeFan() else { return nil }
        let firstAngle: CGFloat
        let secondAngle: CGFloat
        if fan.span >= 359.5 {
            firstAngle = fan.start - 90
            secondAngle = fan.start + 90
        } else {
            let inset = min(1.5, fan.span / 8)
            firstAngle = fan.start + inset
            secondAngle = fan.start + max(fan.span - inset, inset)
        }
        let first = geometry.point(angleDegrees: firstAngle, radius: fan.radius)
        let second = geometry.point(angleDegrees: secondAngle, radius: fan.radius)
        return (fan.anchor, first, second)
    }

    /// 安全三角区（以锚点为顶点、外圈子菜单整段圆弧为底的一整片三角形扇）。
    /// 返回多边形顶点 `[锚点, 外弧起点, 外弧采样点…]`，供调试图层绘制。
    public func safeRegionPolygon(samples: Int = 24) -> [CGPoint] {
        guard let fan = safeFan() else { return [] }
        let stepCount = fan.span >= 359.5 ? max(4, samples) : max(2, min(samples, Int(fan.span / 12)))
        var polygon: [CGPoint] = [fan.anchor]
        let step = fan.span / CGFloat(stepCount)
        for index in 0...stepCount {
            polygon.append(geometry.point(angleDegrees: fan.start + CGFloat(index) * step, radius: fan.radius))
        }
        return polygon
    }

    /// 指针是否在安全三角区内。
    ///
    /// 实现是最直观的「三角形扇」判定：从锚点沿指针方向作一条射线，
    /// 看它打到外圈半径时落在的圆周角度是否在当前分类的外圈子菜单圆弧内。
    /// 在 → 说明指针正朝着（或位于）这个子菜单的某个目标，保持分类不换；
    /// 不在 → 说明指针指的方向根本没有当前分类的目标，才允许换到新的内圈分类。
    public func isInSafeTriangle(_ point: CGPoint) -> Bool {
        guard let fan = safeFan() else { return false }
        if fan.span >= 359.5 {
            // 外圈占满整圈：从锚点向外的任意方向都通向某个目标 → 整片都安全。
            return geometry.polar(point).radius <= geometry.outerLimit
        }
        let dx = point.x - fan.anchor.x
        let dy = point.y - fan.anchor.y
        let a = dx * dx + dy * dy
        guard a > 0.0001 else { return false }
        let ox = fan.anchor.x - geometry.center.x
        let oy = fan.anchor.y - geometry.center.y
        let b = 2 * (ox * dx + oy * dy)
        let c = ox * ox + oy * oy - fan.radius * fan.radius
        let discriminant = b * b - 4 * a * c
        guard discriminant >= 0 else { return false }
        let t = (-b + sqrt(discriminant)) / (2 * a)
        guard t > 0 else { return false }
        let hitX = ox + t * dx
        let hitY = oy + t * dy
        var hitAngle = atan2(hitY, hitX) * 180 / .pi
        if hitAngle < 0 { hitAngle += 360 }
        var relative = (hitAngle - fan.start).truncatingRemainder(dividingBy: 360)
        if relative < 0 { relative += 360 }
        return relative <= fan.span
    }

    /// 指针是否在安全三角区或当前展开分类的内圈分片里。
    public func isProtected(_ point: CGPoint) -> Bool {
        guard let active = expanded else { return false }
        let (radius, angle) = geometry.polar(point)
        if radius >= geometry.outerFrom - geometry.bandTolerance { return true }
        if category(atAngle: angle) == active { return true }
        return isInSafeTriangle(point)
    }

    static func pointInTriangle(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> Bool {
        func cross(_ o: CGPoint, _ u: CGPoint, _ v: CGPoint) -> CGFloat {
            (u.x - o.x) * (v.y - o.y) - (u.y - o.y) * (v.x - o.x)
        }
        let d1 = cross(p, a, b)
        let d2 = cross(p, b, c)
        let d3 = cross(p, c, a)
        let hasNegative = d1 < -0.0001 || d2 < -0.0001 || d3 < -0.0001
        let hasPositive = d1 > 0.0001 || d2 > 0.0001 || d3 > 0.0001
        return !(hasNegative && hasPositive)
    }

    // MARK: 更新

    /// 把指针位置喂给状态机。`point` 是面板坐标（左上角为原点，y 向下）。
    /// 返回：选中的外圈目标是否发生变化（true 时上层可触发触感反馈）。
    @discardableResult
    public mutating func update(pointer point: CGPoint) -> Bool {
        guard !plan.isEmpty else { return false }
        let (radius, angle) = geometry.polar(point)

        // 1. 圆心死区：清掉悬停和锚点，但不收拢已展开的外圈——在圆心附近回手不会闪。
        if radius < geometry.deadRadius {
            let changed = hoveredItemIndex != nil
            hoveredCategory = nil
            hoveredItemIndex = nil
            anchor = nil
            return changed
        }

        // 2. 离开菜单：全部收拢。
        if radius > geometry.outerLimit {
            let changed = hoveredItemIndex != nil
            expanded = nil
            hoveredCategory = nil
            hoveredItemIndex = nil
            anchor = nil
            return changed
        }

        // 3. 外圈（含缝隙靠外的一半）：只属于已展开的分类，绝不在这里换分类。
        if radius >= geometry.outerFrom - geometry.bandTolerance {
            if expanded == nil {
                expanded = category(atAngle: angle)
                anchor = point
            }
            guard let active = expanded, let index = groupIndex(active) else { return false }
            // 「复制」「暂存架」是内圈直接动作：移到外圈不算选中，避免误触发。
            if active.isDirectAction {
                let changed = hoveredItemIndex != nil
                hoveredItemIndex = nil
                hoveredCategory = nil
                return changed
            }
            hoveredCategory = active
            let group = plan.groups[index]
            let arc = geometry.outerArc(categoryIndex: index, categoryCount: plan.groups.count, itemCount: group.items.count)
            let newIndex = outerItemIndex(
                angle: angle,
                radius: radius,
                arcStart: arc.start,
                arcSpan: arc.span,
                count: group.items.count,
                current: hoveredItemIndex
            )
            let changed = newIndex != hoveredItemIndex
            hoveredItemIndex = newIndex
            return changed
        }

        // 4. 内圈（含缝隙靠内的一半）。
        let under = category(atAngle: angle)
        if let active = expanded, let activeIndex = groupIndex(active) {
            // 仍停留在母项分片内：保持并刷新锚点（每一次移动都可以作为新的起点）。
            if under == active {
                let changed = hoveredItemIndex != nil
                hoveredCategory = active
                hoveredItemIndex = nil
                anchor = point
                return changed
            }
            // 斜着穿向子菜单：在安全三角区内就不换分类。
            // 直接动作（复制 / 暂存架）没有外圈子菜单，不参与安全三角区保护。
            if !active.isDirectAction, isInSafeTriangle(point) {
                let changed = hoveredItemIndex != nil
                hoveredCategory = active
                hoveredItemIndex = nil
                return changed
            }
            _ = activeIndex
        }

        // 5. 换到新的分类，以当前指针为新锚点。
        guard let under else { return false }
        let changed = hoveredItemIndex != nil
        expanded = under
        hoveredCategory = under
        hoveredItemIndex = nil
        anchor = point
        return changed
    }

    /// 指针离开面板。
    @discardableResult
    public mutating func clearHover() -> Bool {
        let changed = hoveredItemIndex != nil
        hoveredItemIndex = nil
        hoveredCategory = nil
        anchor = nil
        return changed
    }

    /// 完全重置。
    public mutating func reset() {
        expanded = nil
        hoveredCategory = nil
        hoveredItemIndex = nil
        anchor = nil
    }

    // MARK: 外圈目标判定（带滞回）

    /// 把角度映射到外圈目标。`arcStart` 可以小于 0 或大于 360（只是一个参考起点）。
    private func outerItemIndex(
        angle: CGFloat,
        radius: CGFloat,
        arcStart: CGFloat,
        arcSpan: CGFloat,
        count: Int,
        current: Int?
    ) -> Int? {
        guard count > 0, arcSpan > 0 else { return nil }
        var relative = (angle - arcStart).truncatingRemainder(dividingBy: 360)
        if relative < 0 { relative += 360 }
        if arcSpan < 359.5, relative > arcSpan { return nil }

        let per = arcSpan / CGFloat(count)
        let raw = min(max(Int(relative / per), 0), count - 1)
        guard let current, current >= 0, current < count, raw != current else {
            return raw
        }
        // 边界滞回：指针要离开当前分片超过约 4pt 的弧长才切换。
        let hysteresis = atan2(4, max(radius, 1)) * 180 / .pi
        let currentStart = CGFloat(current) * per
        let currentEnd = currentStart + per
        if relative >= currentStart - hysteresis, relative <= currentEnd + hysteresis {
            return current
        }
        // 整圈时首尾分片在 0°/360° 处相接，也要照顾。
        if arcSpan >= 359.5 {
            if current == 0, relative >= 360 - hysteresis { return current }
            if current == count - 1, relative <= hysteresis { return current }
        }
        return raw
    }
}
