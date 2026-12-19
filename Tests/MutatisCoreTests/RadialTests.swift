import Testing
import Foundation
import CoreGraphics
@testable import MutatisCore

@Suite("圆环计划")
struct RadialPlanTests {

    let native = ToolAvailability()
    let all = ToolAvailability(hasMagick: true, hasEbookConvert: true, hasLibreOffice: true, hasFFmpeg: true)
    let ffmpeg = ToolAvailability(hasFFmpeg: true)

    @Test("图片输入分成图片与文档两组，OCR 与合并 PDF 有中文标题")
    func imagePlan() {
        let single = RadialPlan.make(inputs: [.png], tools: native, includeActions: false)
        #expect(single.groups.map(\.category) == [.image, .document])
        let image = single.groups[0]
        #expect(image.items.count == 7)
        #expect(!image.items.contains { $0.format == .png })  // 同格式不出现
        #expect(image.items.contains { $0.format == .jpeg })
        let doc = single.groups[1]
        #expect(doc.items.first?.format == .pdf)
        #expect(doc.items.first?.title == "PDF")
        #expect(doc.items.last?.format == .txt)
        #expect(doc.items.last?.title == "文字识别")

        let pair = RadialPlan.make(inputs: [.png, .jpeg], tools: native, includeActions: false)
        let pdf = pair.groups[1].items.first { $0.format == .pdf }
        #expect(pdf?.title == "合并 PDF")
        #expect(pair.detail(for: pdf!, fileCount: 2) == "把这 2 个文件合并为一份 PDF")
        let ocr = pair.groups[1].items.first { $0.format == .txt }!
        #expect(pair.detail(for: ocr, fileCount: 2).contains("识别图片或 PDF 里的文字"))
    }

    @Test("多份 PDF 可以合并；单份 PDF 没有 PDF 目标")
    func pdfPlan() {
        let one = RadialPlan.make(inputs: [.pdf], tools: native, includeActions: false)
        #expect(one.groups.map(\.category) == [.image, .document])
        #expect(one.groups[0].items.count == 8)
        #expect(one.groups[0].items.contains { $0.format == .png })
        #expect(one.groups[1].items.map(\.format) == [.txt])
        #expect(one.groups[1].items[0].title == "文字识别")

        let two = RadialPlan.make(inputs: [.pdf, .pdf], tools: native, includeActions: false)
        let merge = two.groups[1].items.first { $0.format == .pdf }
        #expect(merge?.title == "合并 PDF")
        #expect(two.detail(for: merge!, fileCount: 2) == "把这 2 个文件合并为一份 PDF")
    }

    @Test("视频输入提供音频与视频两组；音频优先在上方")
    func videoPlan() {
        let plan = RadialPlan.make(inputs: [.mp4], tools: ffmpeg, includeActions: false)
        #expect(plan.groups.map(\.category) == [.audio, .video])
        #expect(plan.groups[0].items.map(\.format) == [.m4a, .mp3, .wav, .aac, .flac, .ogg, .opus, .aiff])
        #expect(plan.groups[1].items.count == 6)  // mp4 与源相同被排除
        #expect(plan.groups[1].items.contains { $0.format == .mov })
        let m4a = plan.groups[0].items[0]
        #expect(plan.detail(for: m4a, fileCount: 1).contains("从视频提取音轨"))
        let mp4 = plan.groups[1].items.first { $0.format == .mov }!
        #expect(plan.detail(for: mp4, fileCount: 1).contains("重新编码为 MOV 视频"))
    }

    @Test("没有 ffmpeg 时视频只显示系统原生能做的 M4A / MP4 / MOV / M4V")
    func videoWithoutFFmpeg() {
        let plan = RadialPlan.make(inputs: [.mov], tools: native, includeActions: false)
        #expect(plan.groups.map(\.category) == [.audio, .video])
        #expect(plan.groups[0].items.map(\.format) == [.m4a])
        // mov 是源格式被排除，剩下 mp4 / m4v
        #expect(plan.groups[1].items.map(\.format) == [.mp4, .m4v])
    }

    @Test("混合批次按源类型取并集，分组固定排序")
    func mixedPlan() {
        let plan = RadialPlan.make(inputs: [.png, .mp4], tools: ffmpeg, includeActions: false)
        #expect(plan.groups.map(\.category) == [.image, .document, .audio, .video])
        #expect(plan.groups[0].items.contains { $0.format == .webp } == false)  // 没有 magick
        let withMagick = RadialPlan.make(inputs: [.png], tools: all, includeActions: false)
        #expect(withMagick.groups[0].items.contains { $0.format == .webp })
        #expect(withMagick.groups[0].items.contains { $0.format == .jxl })
        #expect(withMagick.groups[0].items.contains { $0.format == .ico })
    }

    @Test("Office / 电子书 / 文本走同一张能力矩阵")
    func officeAndEbooks() {
        #expect(RadialPlan.make(inputs: [.docx], tools: native, includeActions: false).isEmpty)
        let doc = RadialPlan.make(inputs: [.docx], tools: all, includeActions: false)
        #expect(doc.groups.map(\.category) == [.document])
        #expect(doc.groups[0].items.map(\.format) == [.pdf])

        let md = RadialPlan.make(inputs: [.md], tools: native, includeActions: false)
        #expect(md.groups.map(\.category) == [.document])
        #expect(md.groups[0].items.map(\.format) == [.pdf])

        let book = RadialPlan.make(inputs: [.epub], tools: all, includeActions: false)
        #expect(book.groups.map(\.category) == [.ebook])
        #expect(book.groups[0].items.map(\.format) == [.mobi, .azw3])
    }

    @Test("无法识别的 URL 得到空计划")
    func unknownURL() {
        let plan = RadialPlan.make(urls: [URL(fileURLWithPath: "/tmp/a.unknownext")], tools: all, includeActions: false)
        #expect(plan.isEmpty)
        #expect(RadialPlan.candidates(for: [.png], tools: native).first == .pdf)
    }

    @Test("分类归属覆盖所有格式")
    func categoryCoverage() {
        #expect(RadialCategory.of(.png) == .image)
        #expect(RadialCategory.of(.webp) == .image)
        #expect(RadialCategory.of(.pdf) == .document)
        #expect(RadialCategory.of(.txt) == .document)
        #expect(RadialCategory.of(.m4a) == .audio)
        #expect(RadialCategory.of(.mp4) == .video)
        #expect(RadialCategory.of(.epub) == .ebook)
    }
}

@Suite("圆环几何与悬停：安全三角区")
struct RadialHoverTests {

    let geo = RadialGeometry.standard

    @Test("内圈从正上方开始，分类居中排布")
    func innerRanges() {
        let four = geo.innerRange(index: 0, count: 4)
        #expect(abs(four.start - 225) < 0.001)
        #expect(abs(four.end - 315) < 0.001)
        #expect(abs(geo.innerMid(index: 0, count: 4) - 270) < 0.001)
        #expect(abs(geo.innerMid(index: 1, count: 4) - 360) < 0.001)
        let five = geo.innerRange(index: 2, count: 5)
        #expect(abs(five.start - 378) < 0.001)
    }

    @Test("外圈以分类中心排布，目标多时变宽、最多一整圈")
    func outerArcs() {
        let small = geo.outerArc(categoryIndex: 0, categoryCount: 5, itemCount: 2)
        #expect(abs(small.start - (270 - 36)) < 0.001)
        #expect(abs(small.span - 72) < 0.001)
        let eight = geo.outerArc(categoryIndex: 0, categoryCount: 2, itemCount: 8)
        #expect(abs(eight.start - 134) < 0.001)
        #expect(abs(eight.span - 272) < 0.001)
        let many = geo.outerArc(categoryIndex: 0, categoryCount: 2, itemCount: 14)
        #expect(abs(many.span - 360) < 0.001)
        let r = geo.outerRange(categoryIndex: 0, categoryCount: 2, itemCount: 8, itemIndex: 1)
        #expect(abs(r.start - 168) < 0.001)
        #expect(abs(r.end - 202) < 0.001)
    }

    @Test("极坐标与直角坐标互逆")
    func polarRoundtrip() {
        let p = geo.point(angleDegrees: 123, radius: 77)
        let (radius, angle) = geo.polar(p)
        #expect(abs(radius - 77) < 0.01)
        #expect(abs(angle - 123) < 0.01)
    }

    @Test("安全三角区：斜穿别的分类去外圈时保持原分类，不误切")
    func safeTriangleKeepsCategory() {
        let plan = RadialPlan.make(inputs: [.png], tools: ToolAvailability(), includeActions: false)
        var state = RadialHoverState(plan: plan, geometry: geo)

        // 在图片（index 0，上半圈）的分片里起手
        let anchor = geo.point(angleDegrees: 270, radius: 95)
        state.update(pointer: anchor)
        #expect(state.expanded == .image)
        #expect(state.hoveredCategory == .image)
        #expect(state.hoveredItem == nil)
        #expect(state.safeTriangle() != nil)

        // 指针角度已经落到文档分片（10°），但从锚点沿这个方向看过去是图片外圈的目标
        // （射线打到外圈的角度仍落在图片的外圈圆弧 [151°, 389°] 内）→ 安全，保持图片展开
        let inCorridor = geo.point(angleDegrees: 10, radius: 125)
        #expect(state.category(atAngle: 10) == .document)
        #expect(state.isInSafeTriangle(inCorridor))
        #expect(geo.outerArc(categoryIndex: 0, categoryCount: 2, itemCount: 7).start == 151)
        state.update(pointer: inCorridor)
        #expect(state.expanded == .image)
        #expect(state.hoveredCategory == .image)
        #expect(state.hoveredItem == nil)

        // 同样在文档分片里，但正下方（90°）这个方向没有图片外圈的目标（外圈在底部留了缺口）
        // → 不在安全区，真正切到文档
        let outside = geo.point(angleDegrees: 90, radius: 125)
        #expect(state.category(atAngle: 90) == .document)
        #expect(!state.isInSafeTriangle(outside))
        state.update(pointer: outside)
        #expect(state.expanded == .document)
        #expect(state.hoveredCategory == .document)
    }

    @Test("圆心死区：清掉悬停与锚点，回摆不会闪；重新出去可换分类")
    func deadZone() {
        let plan = RadialPlan.make(inputs: [.png], tools: ToolAvailability(), includeActions: false)
        var state = RadialHoverState(plan: plan, geometry: geo)
        let top = geo.point(angleDegrees: 270, radius: 95)
        state.update(pointer: top)
        #expect(state.expanded == .image)
        let corridor = geo.point(angleDegrees: 10, radius: 125)
        state.update(pointer: corridor)
        #expect(state.expanded == .image)  // 还在安全区里保护着
        #expect(state.hoveredCategory == .image)

        state.update(pointer: geo.center)
        #expect(state.hoveredCategory == nil)
        #expect(state.hoveredItemIndex == nil)
        #expect(state.anchor == nil)
        #expect(state.expanded == .image)  // 展开不回缩，避免闪

        state.update(pointer: corridor)
        #expect(state.expanded == .document)  // 从圆心重新出发，换分类
        #expect(state.hoveredCategory == .document)
        #expect(state.anchor == corridor)
    }

    @Test("外圈选中正确目标，越过边界要超过滞回距离才换选")
    func outerSelectionHysteresis() {
        let plan = RadialPlan.make(inputs: [.mp4], tools: ToolAvailability(hasFFmpeg: true), includeActions: false)
        #expect(plan.groups.map(\.category) == [.audio, .video])
        var state = RadialHoverState(plan: plan, geometry: geo)
        state.update(pointer: geo.point(angleDegrees: 270, radius: 95))
        #expect(state.expanded == .audio)

        // 音频外圈：start 134°，8 项，每项 34°
        state.update(pointer: geo.point(angleDegrees: 150, radius: 180))
        #expect(state.hoveredCategory == .audio)
        #expect(state.hoveredItemIndex == 0)
        #expect(state.hoveredItem?.format == .m4a)

        // 刚过 168° 边界 1°（约 3pt 弧长）→ 仍停在第 0 项
        let changedAtEdge = state.update(pointer: geo.point(angleDegrees: 169, radius: 180))
        #expect(changedAtEdge == false)
        #expect(state.hoveredItemIndex == 0)

        // 深入第 1 项 → 换到 MP3
        let changedInside = state.update(pointer: geo.point(angleDegrees: 172, radius: 180))
        #expect(changedInside == true)
        #expect(state.hoveredItemIndex == 1)
        #expect(state.hoveredItem?.format == .mp3)

        // 反向刚回到第 0 项边界内 1° → 滞回仍保留第 1 项
        state.update(pointer: geo.point(angleDegrees: 167, radius: 180))
        #expect(state.hoveredItemIndex == 1)
        // 再往深处回到第 0 项 → 换回 M4A
        state.update(pointer: geo.point(angleDegrees: 164, radius: 180))
        #expect(state.hoveredItemIndex == 0)
    }

    @Test("外圈不会换分类；角度落在外圈子菜单以外时不选中目标")
    func outerBandNeverSwitchesCategory() {
        let plan = RadialPlan.make(inputs: [.png], tools: ToolAvailability(), includeActions: false)
        var state = RadialHoverState(plan: plan, geometry: geo)
        state.update(pointer: geo.point(angleDegrees: 270, radius: 95))
        #expect(state.expanded == .image)

        // 图片外圈：count 7 → span max(180, 7*34=238)=238，start 151°
        // 60° 在外圈角度范围之外，但指针在外圈带 → 不换分类、不选中
        state.update(pointer: geo.point(angleDegrees: 60, radius: 180))
        #expect(state.expanded == .image)
        #expect(state.hoveredCategory == .image)
        #expect(state.hoveredItem == nil)

        // 回到外圈带内、落在某个目标上 → 选中它
        state.update(pointer: geo.point(angleDegrees: 160, radius: 180))
        #expect(state.hoveredItem != nil)
        #expect(state.hoveredCategory == .image)
    }

    @Test("离开圆环范围会收拢全部状态")
    func outsideMenu() {
        let plan = RadialPlan.make(inputs: [.png], tools: ToolAvailability(), includeActions: false)
        var state = RadialHoverState(plan: plan, geometry: geo)
        state.update(pointer: geo.point(angleDegrees: 270, radius: 95))
        state.update(pointer: geo.point(angleDegrees: 270 + 10, radius: 180))
        #expect(state.hoveredItem != nil)
        state.update(pointer: geo.point(angleDegrees: 270, radius: geo.outerLimit + 10))
        #expect(state.expanded == nil)
        #expect(state.hoveredCategory == nil)
        #expect(state.hoveredItem == nil)
        #expect(state.anchor == nil)
    }

    @Test("空计划不会崩溃也不会选中")
    func emptyPlan() {
        let plan = RadialPlan.make(inputs: [], tools: ToolAvailability(), includeActions: false)
        var state = RadialHoverState(plan: plan, geometry: geo)
        #expect(state.update(pointer: geo.point(angleDegrees: 270, radius: 100)) == false)
        #expect(state.hoveredCategory == nil)
        #expect(state.expanded == nil)
    }
}

@Suite("圆环工具：编辑 / 复制 / 暂存架")
struct RadialActionPlanTests {
    let native = ToolAvailability()
    let all = ToolAvailability(hasMagick: true, hasEbookConvert: true, hasLibreOffice: true, hasFFmpeg: true)

    @Test("图片输入得到转换 + 编辑 + 复制 + 暂存架")
    func imageActions() {
        let plan = RadialPlan.make(inputs: [.png], tools: native)
        #expect(plan.groups.map(\.category) == [.image, .document, .edit, .copy, .shelf])
        #expect(plan.editActions == [.rotate, .resize, .shrink, .stripMetadata])
        let copy = plan.groups.first { $0.category == .copy }!
        #expect(copy.items.first?.kind == .copy)
        #expect(copy.items.first?.format == nil)
        #expect(plan.groups.first { $0.category == .shelf }!.items.first?.kind == .shelf)
        let edit = plan.groups.first { $0.category == .edit }!
        #expect(edit.items.allSatisfy { $0.format == nil && $0.editAction != nil })
    }

    @Test("JPEG 有损可压缩；两张图可纵向拼接")
    func lossyAndStack() {
        let single = RadialPlan.make(inputs: [.jpeg], tools: native)
        #expect(single.editActions.contains(.compress))
        #expect(!single.editActions.contains(.stack))
        let pair = RadialPlan.make(inputs: [.png, .jpeg], tools: native)
        #expect(pair.editActions.contains(.compress))
        #expect(pair.editActions.contains(.stack))
        #expect(pair.editActions.first == .rotate)
    }

    @Test("PDF 的编辑：旋转与拆分；视频只有复制 / 暂存架，没有编辑")
    func pdfAndVideoActions() {
        let pdf = RadialPlan.make(inputs: [.pdf], tools: native)
        #expect(pdf.editActions == [.rotate, .splitPDF])
        let video = RadialPlan.make(inputs: [.mp4], tools: ToolAvailability(hasFFmpeg: true))
        #expect(video.groups.map(\.category) == [.audio, .video, .copy, .shelf])
        #expect(video.editActions.isEmpty)
    }

    @Test("无论有没有可转换格式，复制与暂存架都在")
    func alwaysCopyAndShelf() {
        let empty = RadialPlan.make(inputs: [], tools: native)
        #expect(empty.groups.map(\.category) == [.copy, .shelf])
        #expect(!empty.isEmpty)
        let unknown = RadialPlan.make(urls: [URL(fileURLWithPath: "/tmp/a.unknownext")], tools: native)
        #expect(unknown.groups.map(\.category) == [.copy, .shelf])
    }

    @Test("编辑标题与说明使用偏好里的数值")
    func editTitlesFollowPreferences() {
        var prefs = RadialPreferences()
        prefs.resizeEdge = 1280
        prefs.targetSizeKB = 500
        prefs.compressQuality = 0.45
        let plan = RadialPlan.make(inputs: [.jpeg], tools: native, preferences: prefs)
        let edit = plan.groups.first { $0.category == .edit }!
        let titles = edit.items.map(\.title)
        #expect(titles.contains("缩到 1280px"))
        #expect(titles.contains("压到 500 KB内"))
        #expect(titles.contains("压缩图片"))
        let compressItem = edit.items.first { $0.editAction == .compress }!
        #expect(plan.detail(for: compressItem, fileCount: 1, preferences: prefs).contains("45%"))
        let shrinkItem = edit.items.first { $0.editAction == .shrink }!
        #expect(plan.detail(for: shrinkItem, fileCount: 1, preferences: prefs).contains("500 KB"))
    }

    @Test("复制 / 暂存架的说明文案")
    func directDetails() {
        let plan = RadialPlan.make(inputs: [.png], tools: native)
        let copy = plan.groups.first { $0.category == .copy }!.items[0]
        #expect(plan.detail(for: copy, fileCount: 3).contains("3 个文件复制到剪贴板"))
        let shelf = plan.groups.first { $0.category == .shelf }!.items[0]
        #expect(plan.detail(for: shelf, fileCount: 1).contains("暂存架"))
    }
}

@Suite("圆环直接动作与全圈安全区")
struct RadialActionHoverTests {
    let geo = RadialGeometry.standard

    @Test("内圈「复制」悬停即选中；移到外圈取消；可直接换到「暂存架」")
    func directActionHover() {
        let plan = RadialPlan.make(inputs: [.png], tools: ToolAvailability())
        #expect(plan.groups.map(\.category) == [.image, .document, .edit, .copy, .shelf])
        var state = RadialHoverState(plan: plan, geometry: geo)
        let copyPoint = geo.point(angleDegrees: 126, radius: 92)  // index 3：复制
        #expect(state.category(atAngle: 126) == .copy)
        state.update(pointer: copyPoint)
        #expect(state.expanded == .copy)
        #expect(state.hoveredCategory == .copy)
        #expect(state.hoveredItem == nil)   // 直接动作不需要外圈目标

        // 移到外圈：复制只在内圈生效，外圈不算选中
        state.update(pointer: geo.point(angleDegrees: 126, radius: 180))
        #expect(state.expanded == .copy)
        #expect(state.hoveredCategory == nil)
        #expect(state.hoveredItem == nil)

        // 直接动作没有外圈子菜单，不享受安全三角区保护：直接移到暂存架分片即可切换
        let shelfPoint = geo.point(angleDegrees: 198, radius: 92)  // index 4：暂存架
        #expect(state.category(atAngle: 198) == .shelf)
        state.update(pointer: shelfPoint)
        #expect(state.expanded == .shelf)
        #expect(state.hoveredCategory == .shelf)
        #expect(state.hoveredItem == nil)
    }

    @Test("外圈占满整圈时，任意方向朝外都受安全区保护")
    func fullCircleSafeRegion() {
        let all = ToolAvailability(hasMagick: true, hasEbookConvert: true, hasLibreOffice: true, hasFFmpeg: true)
        let plan = RadialPlan.make(inputs: [.png], tools: all)
        let image = plan.groups.first { $0.category == .image }!
        #expect(image.items.count == 11)
        let arc = geo.outerArc(categoryIndex: 0, categoryCount: plan.groups.count, itemCount: image.items.count)
        #expect(arc.span == 360)
        var state = RadialHoverState(plan: plan, geometry: geo)
        state.update(pointer: geo.point(angleDegrees: 270, radius: 95))
        #expect(state.expanded == .image)
        // 下方 70° 在 5 个分类时是「编辑」分片，但外圈整圈都是图片的目标方向 → 保持图片
        let below = geo.point(angleDegrees: 70, radius: 120)
        #expect(state.category(atAngle: 70) == .edit)
        #expect(state.isInSafeTriangle(below))
        state.update(pointer: below)
        #expect(state.expanded == .image)
        // 整圈外圈从分类中心角（正上方）开始排：第一个是 JPEG
        state.update(pointer: geo.point(angleDegrees: 270, radius: 180))
        #expect(state.hoveredItem?.format == .jpeg)
    }
}


@Suite("仪表盘几何（1.2 重设计）")
struct DialGeometryTests {
    @Test("中心 Hub、内圈、外圈、外缘刻度、底部信息栏逐层向外且都在面板内")
    func layeredGeometry() {
        let g = RadialGeometry.standard
        #expect(g.coreRadius < g.innerFrom)
        #expect(g.deadRadius < g.innerFrom)
        #expect(g.innerFrom < g.innerTo)
        #expect(g.innerTo < g.outerFrom)
        #expect(g.outerFrom < g.outerTo)
        #expect(g.outerTo < g.outerLimit)
        #expect(g.outerLimit < g.panelSize.width / 2)
        #expect(g.center.x - g.outerTo > 0)
        #expect(g.center.y - g.outerTo > 0)
        #expect(g.center.y + g.outerTo < g.captionY)
        #expect(g.captionY + 22 < g.panelSize.height)
    }

    @Test("新的内外圈半径仍然让三种情况各就各位")
    func hitBandsAfterResize() {
        let g = RadialGeometry.standard
        let innerMid = (g.innerFrom + g.innerTo) / 2
        let outerMid = (g.outerFrom + g.outerTo) / 2
        #expect(innerMid > g.deadRadius && innerMid < g.innerTo)
        #expect(outerMid > g.outerFrom && outerMid < g.outerLimit)
        #expect((g.innerTo + g.outerFrom) / 2 < g.outerFrom - g.bandTolerance + 1)
    }
}
