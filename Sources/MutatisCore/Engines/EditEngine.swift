import Foundation
import CoreGraphics
import ImageIO
import PDFKit
import UniformTypeIdentifiers

/// 圆环里的「编辑」动作：旋转、缩放、压缩、压到指定大小、清除元数据、纵向拼接、拆分 PDF。
/// 全部用系统框架在本机完成，结果总是另存新文件，不改原文件。
///
/// 部分思路参考 SATF（https://github.com/tran-minh-khoi/SATF）的 Converter.swift（MIT），
/// 按 Mutatis 的 Format / RadialPreferences / 错误处理重写。
public enum EditEngine {

    /// ImageIO 能原样写出的可编辑图片格式。
    public static let editableImageFormats: Set<Format> = [
        .png, .jpeg, .tiff, .heic, .bmp, .gif, .avif, .jp2,
    ]

    /// 这些格式有损，适合重新压缩。
    public static let lossyEditableFormats: Set<Format> = [.jpeg, .heic, .avif, .jp2]

    // MARK: 入口

    public static func run(
        _ action: EditAction,
        files: [URL],
        preferences: RadialPreferences
    ) throws -> [URL] {
        guard !files.isEmpty else {
            throw ConversionError.unsupported("没有可以处理的文件")
        }
        switch action {
        case .rotate: return try rotate(files, preferences)
        case .resize: return try resize(files, preferences)
        case .compress: return try compress(files, preferences)
        case .shrink: return try shrink(files, preferences)
        case .stripMetadata: return try stripMetadata(files, preferences)
        case .stack: return try stack(files, preferences)
        case .splitPDF: return try splitPDF(files, preferences)
        }
    }

    // MARK: 旋转

    private static func rotate(_ files: [URL], _ preferences: RadialPreferences) throws -> [URL] {
        var outputs: [URL] = []
        for file in files {
            try Task.checkCancellation()
            guard let format = Format.from(url: file) else { continue }
            if format == .pdf {
                guard let document = PDFDocument(url: file) else {
                    throw ConversionError.engine("打不开 PDF：\(file.lastPathComponent)")
                }
                if document.isLocked {
                    throw ConversionError.unsupported("\(file.lastPathComponent) 有密码保护")
                }
                for index in 0..<document.pageCount {
                    if let page = document.page(at: index) {
                        page.rotation = (page.rotation + 90) % 360
                    }
                }
                let destination = destination(for: file, ext: "pdf", suffix: " 旋转", preferences: preferences)
                guard document.write(to: destination) else {
                    throw ConversionError.engine("写入失败：\(destination.lastPathComponent)")
                }
                outputs.append(destination)
            } else if editableImageFormats.contains(format) {
                guard let image = orientedImage(file, maxPixel: nil),
                      let turned = rotateClockwise(image) else {
                    throw ConversionError.engine("读不出这个图片：\(file.lastPathComponent)")
                }
                let destination = destination(for: file, ext: format.fileExtension, suffix: " 旋转", preferences: preferences)
                try encode(turned, to: destination, format: format, quality: preferences.imageQuality)
                outputs.append(destination)
            }
        }
        guard !outputs.isEmpty else {
            throw ConversionError.unsupported("选中的文件里没有可旋转的图片或 PDF")
        }
        return outputs
    }

    // MARK: 缩放

    private static func resize(_ files: [URL], _ preferences: RadialPreferences) throws -> [URL] {
        let edge = preferences.resizeEdge
        var outputs: [URL] = []
        var skipped = 0
        for file in files {
            try Task.checkCancellation()
            guard let format = Format.from(url: file), editableImageFormats.contains(format) else { continue }
            guard let size = pixelSize(file) else {
                throw ConversionError.engine("读不出这个图片：\(file.lastPathComponent)")
            }
            guard Int(max(size.width, size.height)) > edge else {
                skipped += 1
                continue
            }
            guard let image = orientedImage(file, maxPixel: edge) else {
                throw ConversionError.engine("缩放失败：\(file.lastPathComponent)")
            }
            let destination = destination(for: file, ext: format.fileExtension, suffix: " \(edge)px", preferences: preferences)
            try encode(image, to: destination, format: format, quality: preferences.imageQuality)
            outputs.append(destination)
        }
        guard !outputs.isEmpty else {
            if skipped > 0 {
                throw ConversionError.unsupported("图片已经不大于 \(edge)px，不用再缩小")
            }
            throw ConversionError.unsupported("选中的文件里没有可缩放的图片")
        }
        return outputs
    }

    // MARK: 压缩

    private static func compress(_ files: [URL], _ preferences: RadialPreferences) throws -> [URL] {
        var outputs: [URL] = []
        for file in files {
            try Task.checkCancellation()
            guard let format = Format.from(url: file), lossyEditableFormats.contains(format) else { continue }
            guard let image = orientedImage(file, maxPixel: nil) else {
                throw ConversionError.engine("读不出这个图片：\(file.lastPathComponent)")
            }
            let destination = destination(for: file, ext: format.fileExtension, suffix: " 压缩", preferences: preferences)
            try encode(image, to: destination, format: format, quality: preferences.compressQuality)
            let newSize = fileSize(destination)
            if newSize >= fileSize(file) {
                try? FileManager.default.removeItem(at: destination)
                continue
            }
            outputs.append(destination)
        }
        guard !outputs.isEmpty else {
            throw ConversionError.unsupported("图片已经压得很小了，没有生成更小的文件")
        }
        return outputs
    }

    // MARK: 压到指定大小以内

    private static func shrink(_ files: [URL], _ preferences: RadialPreferences) throws -> [URL] {
        let limitBytes = preferences.targetSizeKB * 1000
        let label = EditAction.sizeLabel(preferences.targetSizeKB)
        var outputs: [URL] = []
        for file in files {
            try Task.checkCancellation()
            guard let format = Format.from(url: file), editableImageFormats.contains(format) else { continue }
            guard fileSize(file) > limitBytes else { continue }
            guard let full = orientedImage(file, maxPixel: nil) else {
                throw ConversionError.engine("读不出这个图片：\(file.lastPathComponent)")
            }

            // 有损格式保持原格式；PNG / TIFF 这类无损格式写成 JPEG 才能明显变小。
            let outputFormat: Format = lossyEditableFormats.contains(format) ? format : .jpeg
            var image = full
            while true {
                try Task.checkCancellation()
                var low = 0.3
                var high = 0.92
                var best: Data?
                if let data = encodedData(image, format: outputFormat, quality: low), data.count <= limitBytes {
                    best = data
                    for _ in 0..<6 {
                        let mid = (low + high) / 2
                        if let candidate = encodedData(image, format: outputFormat, quality: mid),
                           candidate.count <= limitBytes {
                            best = candidate
                            low = mid
                        } else {
                            high = mid
                        }
                    }
                }
                if let best {
                    let destination = destination(
                        for: file,
                        ext: outputFormat.fileExtension,
                        suffix: " 小于\(label)",
                        preferences: preferences
                    )
                    try best.write(to: destination)
                    outputs.append(destination)
                    break
                }
                let width = image.width * 4 / 5
                let height = image.height * 4 / 5
                guard max(width, height) >= 320, let smaller = scaled(image, width: width, height: height) else {
                    throw ConversionError.unsupported("压不到 \(label) 以内，试试换一张图片")
                }
                image = smaller
            }
        }
        guard !outputs.isEmpty else {
            throw ConversionError.unsupported("图片已经小于 \(label)，不用再压")
        }
        return outputs
    }

    // MARK: 清除元数据

    private static func stripMetadata(_ files: [URL], _ preferences: RadialPreferences) throws -> [URL] {
        var outputs: [URL] = []
        for file in files {
            try Task.checkCancellation()
            guard let format = Format.from(url: file), editableImageFormats.contains(format) else { continue }
            guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
                  let sourceType = CGImageSourceGetType(source) else {
                throw ConversionError.engine("读不出这个图片：\(file.lastPathComponent)")
            }
            let destination = destination(for: file, ext: format.fileExtension, suffix: " 清除信息", preferences: preferences)
            guard let dest = CGImageDestinationCreateWithURL(destination as CFURL, sourceType, 1, nil) else {
                throw ConversionError.engine("无法创建输出：\(destination.lastPathComponent)")
            }
            // 换成一份空元数据，只保留方向（否则带 EXIF 旋转的图片会倒）。
            let metadata = CGImageMetadataCreateMutable()
            if let orientation = (CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])?[kCGImagePropertyOrientation] as? NSNumber {
                CGImageMetadataSetValueMatchingImageProperty(
                    metadata,
                    kCGImagePropertyTIFFDictionary,
                    kCGImagePropertyTIFFOrientation,
                    orientation
                )
            }
            let options: [CFString: Any] = [
                kCGImageDestinationMetadata: metadata,
                kCGImageDestinationMergeMetadata: false,
            ]
            if !CGImageDestinationCopyImageSource(dest, source, options as CFDictionary, nil) {
                try? FileManager.default.removeItem(at: destination)
                throw ConversionError.unsupported("这个图片格式不支持清除元数据：\(file.lastPathComponent)")
            }
            outputs.append(destination)
        }
        guard !outputs.isEmpty else {
            throw ConversionError.unsupported("选中的文件里没有可清除信息的图片")
        }
        return outputs
    }

    // MARK: 纵向拼接

    private static func stack(_ files: [URL], _ preferences: RadialPreferences) throws -> [URL] {
        guard files.count >= 2 else {
            throw ConversionError.unsupported("至少要有两张图片才能拼接")
        }
        var images: [CGImage] = []
        for file in files {
            guard let format = Format.from(url: file), editableImageFormats.contains(format),
                  let image = orientedImage(file, maxPixel: nil) else {
                throw ConversionError.unsupported("「纵向拼接」只支持常见图片，\(file.lastPathComponent) 不行")
            }
            images.append(image)
        }
        let result = try stackImages(images)
        let firstFormat = Format.from(url: files[0]) ?? .jpeg
        let outputFormat = editableImageFormats.contains(firstFormat) ? firstFormat : .jpeg
        let destination = destination(for: files[0], ext: outputFormat.fileExtension, suffix: " 拼接", preferences: preferences)
        try encode(result, to: destination, format: outputFormat, quality: preferences.imageQuality)
        return [destination]
    }

    private static func stackImages(_ images: [CGImage]) throws -> CGImage {
        var width = min(images.map(\.width).max() ?? 0, 1600)
        func totalHeight(for width: Int) -> Int {
            images.reduce(0) { $0 + Int((Double($1.height) * Double(width) / Double($1.width)).rounded()) }
        }
        while totalHeight(for: width) > 30_000, width > 400 {
            width = width * 3 / 4
        }
        let total = totalHeight(for: width)
        guard width > 0, total > 0,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: nil, width: width, height: total,
                bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            throw ConversionError.engine("图片太大，内存不够拼接")
        }
        ctx.interpolationQuality = .high
        var top = total
        for image in images {
            let height = Int((Double(image.height) * Double(width) / Double(image.width)).rounded())
            top -= height
            ctx.draw(image, in: CGRect(x: 0, y: top, width: width, height: height))
        }
        guard let result = ctx.makeImage() else {
            throw ConversionError.engine("拼接失败")
        }
        return result
    }

    // MARK: 拆分 PDF

    private static func splitPDF(_ files: [URL], _ preferences: RadialPreferences) throws -> [URL] {
        var outputs: [URL] = []
        for file in files {
            guard Format.from(url: file) == .pdf else { continue }
            guard let document = PDFDocument(url: file) else {
                throw ConversionError.engine("打不开 PDF：\(file.lastPathComponent)")
            }
            if document.isLocked {
                throw ConversionError.unsupported("\(file.lastPathComponent) 有密码保护")
            }
            guard document.pageCount > 1 else {
                throw ConversionError.unsupported("\(file.lastPathComponent) 只有一页，不用拆分")
            }
            for index in 0..<document.pageCount {
                try Task.checkCancellation()
                guard let page = document.page(at: index)?.copy() as? PDFPage else { continue }
                let single = PDFDocument()
                single.insert(page, at: 0)
                let destination = destination(for: file, ext: "pdf", suffix: "-\(index + 1)", preferences: preferences)
                guard single.write(to: destination) else {
                    throw ConversionError.engine("写入失败：\(destination.lastPathComponent)")
                }
                outputs.append(destination)
            }
        }
        guard !outputs.isEmpty else {
            throw ConversionError.unsupported("选中的文件里没有可拆分的 PDF")
        }
        return outputs
    }

    // MARK: 图像工具

    /// 读成正确方向（应用 EXIF 方向）的 CGImage；`maxPixel` 给定时同时按长边缩小。
    static func orientedImage(_ url: URL, maxPixel: Int?) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let width = properties?[kCGImagePropertyPixelWidth] as? Int ?? 0
        let height = properties?[kCGImagePropertyPixelHeight] as? Int ?? 0
        let maxSide = maxPixel ?? max(width, height)
        guard maxSide > 0 else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSide,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
            ?? CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    static func pixelSize(_ url: URL) -> CGSize? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int else { return nil }
        return CGSize(width: width, height: height)
    }

    private static func encode(_ image: CGImage, to destination: URL, format: Format, quality: Double) throws {
        guard let type = format.utType else {
            throw ConversionError.unsupported("不支持的输出格式：\(format.displayName)")
        }
        var properties: [CFString: Any] = [:]
        if ImageIOEngine.isLossy(format) {
            properties[kCGImageDestinationLossyCompressionQuality] = max(0.05, min(1.0, quality))
        }
        try ImageIOEngine.write(image: image, type: type, properties: properties, destination: destination)
    }

    private static func encodedData(_ image: CGImage, format: Format, quality: Double) -> Data? {
        guard let type = format.utType else { return nil }
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil) else { return nil }
        var properties: [CFString: Any] = [:]
        if ImageIOEngine.isLossy(format) {
            properties[kCGImageDestinationLossyCompressionQuality] = max(0.05, min(1.0, quality))
        }
        CGImageDestinationAddImage(dest, image, properties as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }

    private static func rotateClockwise(_ image: CGImage) -> CGImage? {
        let width = image.width
        let height = image.height
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: nil, width: height, height: width,
                bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { return nil }
        // CG 坐标 y 向上：右移再做 -90° 旋转 = 顺时针转 90°。
        ctx.translateBy(x: 0, y: CGFloat(width))
        ctx.rotate(by: -.pi / 2)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return ctx.makeImage()
    }

    private static func scaled(_ image: CGImage, width: Int, height: Int) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: nil, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return ctx.makeImage()
    }

    private static func destination(
        for source: URL,
        ext: String,
        suffix: String,
        preferences: RadialPreferences
    ) -> URL {
        let directory = preferences.outputDirectory ?? source.deletingLastPathComponent()
        let base = source.deletingPathExtension().lastPathComponent + suffix
        var candidate = directory.appendingPathComponent(base).appendingPathExtension(ext)
        var counter = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = directory.appendingPathComponent("\(base) \(counter)").appendingPathExtension(ext)
            counter += 1
        }
        return candidate
    }

    private static func fileSize(_ url: URL) -> Int {
        (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
    }
}
