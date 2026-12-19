import Foundation

// MARK: - 径向菜单的分类与计划

/// 「摇一摇」圆环把 Mutatis 的能力按输出类型分成几组；另有编辑、复制、暂存架三个功能区。
public enum RadialCategory: String, CaseIterable, Sendable, Hashable {
    case image, document, audio, video, ebook, edit, copy, shelf

    public var displayName: String {
        switch self {
        case .image: return "图片"
        case .document: return "文档"
        case .audio: return "音频"
        case .video: return "视频"
        case .ebook: return "电子书"
        case .edit: return "编辑"
        case .copy: return "复制"
        case .shelf: return "暂存架"
        }
    }

    public var symbolName: String {
        switch self {
        case .image: return "photo"
        case .document: return "doc.text"
        case .audio: return "waveform"
        case .video: return "film"
        case .ebook: return "books.vertical"
        case .edit: return "wand.and.stars"
        case .copy: return "doc.on.doc"
        case .shelf: return "tray.and.arrow.down"
        }
    }

    /// 输出格式归到哪个分类。
    public static func of(_ format: Format) -> RadialCategory {
        switch format {
        case .png, .jpeg, .tiff, .heic, .bmp, .gif, .avif, .jp2, .webp, .jxl, .ico, .psd:
            return .image
        case .pdf, .txt, .md, .html, .rtf, .docx, .xlsx, .pptx, .doc, .xls, .ppt, .odt, .ods:
            return .document
        case .m4a, .mp3, .wav, .aac, .flac, .ogg, .opus, .aiff:
            return .audio
        case .mp4, .mov, .mkv, .webm, .avi, .m4v, .ts:
            return .video
        case .epub, .mobi, .azw3:
            return .ebook
        }
    }

    /// 前五个分类是「转换目标」的分组。
    public var isConversionCategory: Bool {
        switch self {
        case .image, .document, .audio, .video, .ebook: return true
        case .edit, .copy, .shelf: return false
        }
    }

    /// 「复制」「暂存架」在内圈悬停时即可执行，不需要再移到外圈。
    public var isDirectAction: Bool { self == .copy || self == .shelf }
}

/// 在圆环里就能做的编辑 / 工具动作（都另存一个新文件，不改原文件）。
public enum EditAction: String, CaseIterable, Sendable, Hashable {
    case rotate, resize, compress, shrink, stripMetadata, stack, splitPDF

    public func title(preferences: RadialPreferences) -> String {
        switch self {
        case .rotate: return "旋转 90°"
        case .resize: return "缩到 \(preferences.resizeEdge)px"
        case .compress: return "压缩图片"
        case .shrink: return "压到 \(Self.sizeLabel(preferences.targetSizeKB))内"
        case .stripMetadata: return "清除元数据"
        case .stack: return "纵向拼接"
        case .splitPDF: return "拆分 PDF"
        }
    }

    public var symbolName: String {
        switch self {
        case .rotate: return "rotate.right"
        case .resize: return "arrow.down.right.and.arrow.up.left"
        case .compress: return "rectangle.compress.vertical"
        case .shrink: return "scalemass"
        case .stripMetadata: return "location.slash"
        case .stack: return "rectangle.split.1x2"
        case .splitPDF: return "scissors"
        }
    }

    public static func sizeLabel(_ kb: Int) -> String {
        kb >= 1000 && kb % 1000 == 0 ? "\(kb / 1000) MB" : "\(kb) KB"
    }
}

/// 一个圆环目标：转成某个格式、做一个编辑动作，或复制 / 放入暂存架。
public enum RadialTargetKind: Sendable, Hashable {
    case convert(Format)
    case edit(EditAction)
    case copy
    case shelf
}

/// 圆环里使用的一组偏好（主窗口设置 + 摇一摇自己的编辑参数）。
public struct RadialPreferences: Sendable, Equatable {
    public var imageQuality: Double = 0.9
    public var pdfDPI: Int = 150
    public var ocrLanguages: [String] = ["zh-Hans", "en-US"]
    public var maxEdge: Int? = nil
    public var outputDirectory: URL? = nil
    /// 「缩到 …px」的目标长边
    public var resizeEdge: Int = 1920
    /// 「压到 … MB 内」的目标大小
    public var targetSizeKB: Int = 1000
    /// 「压缩图片」用的质量
    public var compressQuality: Double = 0.65

    public init() {}

    public func conversionOptions() -> ConversionOptions {
        var options = ConversionOptions()
        options.imageQuality = imageQuality
        options.pdfDPI = pdfDPI
        options.ocrLanguages = ocrLanguages
        options.maxEdge = maxEdge
        options.outputDirectory = outputDirectory
        return options
    }
}

/// 外圈（或内圈的快捷动作）上的一个目标。
public struct RadialItem: Sendable, Equatable, Hashable {
    public let kind: RadialTargetKind
    /// 中文菜单里展示的名字，例如「文字识别」「合并 PDF」「旋转 90°」。
    public let title: String
    public let symbolName: String

    public init(kind: RadialTargetKind, title: String, symbolName: String) {
        self.kind = kind
        self.title = title
        self.symbolName = symbolName
    }

    public init(format: Format, title: String, symbolName: String) {
        self.init(kind: .convert(format), title: title, symbolName: symbolName)
    }

    /// 转换目标的格式；非转换目标为 nil。
    public var format: Format? {
        if case .convert(let format) = kind { return format }
        return nil
    }

    public var editAction: EditAction? {
        if case .edit(let action) = kind { return action }
        return nil
    }
}

/// 一个分类和它的全部可选目标。
public struct RadialGroup: Sendable, Equatable, Identifiable {
    public let category: RadialCategory
    public let items: [RadialItem]

    public var id: String { category.rawValue }

    public init(category: RadialCategory, items: [RadialItem]) {
        self.category = category
        self.items = items
    }
}

/// 给定一批文件的格式，算出圆环里应该出现哪些分类和格式。
/// 转换能力完全复用 `CapabilityMatrix`，不另写一套能力表。
public struct RadialPlan: Sendable, Equatable {
    public let inputs: [Format]
    public let groups: [RadialGroup]

    public var isEmpty: Bool { groups.isEmpty }

    /// 只看转换类的分组。
    public var conversionGroups: [RadialGroup] {
        groups.filter { $0.category.isConversionCategory }
    }

    public var editActions: [EditAction] {
        groups.first { $0.category == .edit }?.items.compactMap(\.editAction) ?? []
    }

    public init(inputs: [Format], groups: [RadialGroup]) {
        self.inputs = inputs
        self.groups = groups.filter { !$0.items.isEmpty }
    }

    /// 和 `Converter.targets(for:)` 相同的合并方式：混合批次按源类型分组后取并集。
    public static func candidates(for inputs: [Format], tools: ToolAvailability) -> [Format] {
        let matrix = CapabilityMatrix()
        var byKind: [CapabilityMatrix.SourceKind: [Format]] = [:]
        for format in inputs {
            byKind[matrix.kind(of: format), default: []].append(format)
        }
        var allowed = Set<Format>()
        for (_, formats) in byKind {
            allowed.formUnion(matrix.targets(for: formats, tools: tools))
        }
        return CapabilityMatrix.targetOrder.filter { allowed.contains($0) }
    }

    /// 根据源格式决定哪些编辑动作适用。
    public static func editActions(for inputs: [Format]) -> [EditAction] {
        let editableImages = inputs.filter { EditEngine.editableImageFormats.contains($0) }
        let hasPDF = inputs.contains(.pdf)
        guard !editableImages.isEmpty || hasPDF else { return [] }

        var actions: [EditAction] = []
        if !editableImages.isEmpty || hasPDF { actions.append(.rotate) }
        if !editableImages.isEmpty {
            if editableImages.contains(where: { EditEngine.lossyEditableFormats.contains($0) }) {
                actions.append(.compress)
            }
            actions.append(.resize)
            actions.append(.shrink)
            actions.append(.stripMetadata)
        }
        if inputs.count >= 2, editableImages.count == inputs.count {
            actions.append(.stack)
        }
        if hasPDF { actions.append(.splitPDF) }
        // 保持便于扫读的固定顺序。
        let order: [EditAction] = [.rotate, .resize, .compress, .shrink, .stripMetadata, .stack, .splitPDF]
        return order.filter { actions.contains($0) }
    }

    public static func make(
        inputs: [Format],
        tools: ToolAvailability,
        preferences: RadialPreferences = RadialPreferences(),
        includeActions: Bool = true
    ) -> RadialPlan {
        let targets = candidates(for: inputs, tools: tools)
        let kinds = Set(inputs.map { CapabilityMatrix().kind(of: $0) })
        var byCategory: [RadialCategory: [RadialItem]] = [:]
        for target in targets {
            let category = RadialCategory.of(target)
            let item = RadialItem(
                format: target,
                title: title(for: target, kinds: kinds, fileCount: inputs.count),
                symbolName: symbol(for: target)
            )
            byCategory[category, default: []].append(item)
        }
        let order: [RadialCategory] = [.image, .document, .audio, .video, .ebook]
        var groups = order.compactMap { category -> RadialGroup? in
            guard let items = byCategory[category], !items.isEmpty else { return nil }
            return RadialGroup(category: category, items: items)
        }

        if includeActions {
            let actions = editActions(for: inputs)
            if !actions.isEmpty {
                let items = actions.map { action in
                    RadialItem(
                        kind: .edit(action),
                        title: action.title(preferences: preferences),
                        symbolName: action.symbolName
                    )
                }
                groups.append(RadialGroup(category: .edit, items: items))
            }
            groups.append(RadialGroup(category: .copy, items: [
                RadialItem(kind: .copy, title: "复制文件", symbolName: "doc.on.doc")
            ]))
            groups.append(RadialGroup(category: .shelf, items: [
                RadialItem(kind: .shelf, title: "放入暂存架", symbolName: "tray.and.arrow.down")
            ]))
        }
        return RadialPlan(inputs: inputs, groups: groups)
    }

    public static func make(
        urls: [URL],
        tools: ToolAvailability,
        preferences: RadialPreferences = RadialPreferences(),
        includeActions: Bool = true
    ) -> RadialPlan {
        // 只认识的文件参与转换；不认识的也能复制 / 进暂存架。
        let formats = urls.compactMap(Format.from(url:))
        return make(inputs: formats, tools: tools, preferences: preferences, includeActions: includeActions)
    }

    // MARK: 文案

    private static func title(for target: Format, kinds: Set<CapabilityMatrix.SourceKind>, fileCount: Int) -> String {
        switch target {
        case .txt where kinds.contains(.image) || kinds.contains(.pdf):
            return "文字识别"
        case .pdf where fileCount > 1 && (kinds == [.image] || kinds == [.pdf]):
            return "合并 PDF"
        default:
            return target.displayName
        }
    }

    private static func symbol(for target: Format) -> String {
        switch target {
        case .png, .jpeg, .tiff, .heic, .bmp, .gif, .avif, .jp2, .webp, .jxl, .ico, .psd:
            return "photo"
        case .pdf:
            return "doc.richtext"
        case .txt:
            return "text.viewfinder"
        case .md, .html, .rtf:
            return "doc.text"
        case .docx, .xlsx, .pptx, .doc, .xls, .ppt, .odt, .ods:
            return "doc.text"
        case .m4a, .mp3, .wav, .aac, .flac, .ogg, .opus, .aiff:
            return "music.note"
        case .mp4, .mov, .mkv, .webm, .avi, .m4v, .ts:
            return "film"
        case .epub, .mobi, .azw3:
            return "book.closed"
        }
    }

    /// 悬停在某个目标上时，底部胶囊里显示的一句人话。
    public func detail(
        for item: RadialItem,
        fileCount: Int,
        preferences: RadialPreferences = RadialPreferences()
    ) -> String {
        switch item.kind {
        case .copy:
            return "把 \(fileCount) 个文件复制到剪贴板，松手即复制"
        case .shelf:
            return "放进暂存架，稍后一起拖出去"
        case .edit(let action):
            return detail(for: action, fileCount: fileCount, preferences: preferences)
        case .convert:
            return detailForConvert(item: item, fileCount: fileCount)
        }
    }

    public func detail(for action: EditAction, fileCount: Int, preferences: RadialPreferences) -> String {
        switch action {
        case .rotate:
            return "顺时针旋转 90°，另存一份；PDF 的每一页一起转"
        case .resize:
            return "长边缩到 \(preferences.resizeEdge)px（只缩不放）"
        case .compress:
            return "按 \(Int((preferences.compressQuality * 100).rounded()))% 质量重新压缩；没变小就不留文件"
        case .shrink:
            return "压到 \(EditAction.sizeLabel(preferences.targetSizeKB)) 以内，必要时缩小尺寸"
        case .stripMetadata:
            return "去掉 EXIF / GPS / 相机信息，像素保持不变"
        case .stack:
            return "把 \(fileCount) 张图片按顺序纵向拼成一张长图"
        case .splitPDF:
            return "每一页另存为一份 PDF"
        }
    }

    private func detailForConvert(item: RadialItem, fileCount: Int) -> String {
        guard let format = item.format else { return "转换为 \(item.title)" }
        let kinds = Set(inputs.map { CapabilityMatrix().kind(of: $0) })
        if format == .txt, kinds.contains(.image) || kinds.contains(.pdf) {
            return "识别图片或 PDF 里的文字，保存为 TXT"
        }
        if format == .pdf, fileCount > 1, kinds == [.image] || kinds == [.pdf] {
            return "把这 \(fileCount) 个文件合并为一份 PDF"
        }
        if kinds == [.video], Format.audioFormats.contains(format) {
            return "从视频提取音轨，保存为 \(format.displayName)"
        }
        if format == .png || format == .jpeg || format == .tiff {
            if kinds == [.pdf] {
                return "把 PDF 的每一页渲染成 \(format.displayName)"
            }
        }
        if format == .heic || format == .avif || format == .jp2 {
            return "转换为 \(format.displayName) 格式"
        }
        if Format.videoFormats.contains(format), kinds == [.video] {
            return "重新编码为 \(format.displayName) 视频"
        }
        if Format.audioFormats.contains(format), kinds == [.audio] {
            return "转换为 \(format.displayName) 音频"
        }
        return "转换为 \(item.title)"
    }
}
