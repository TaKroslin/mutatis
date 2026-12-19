import Testing
import Foundation
import CoreGraphics
import ImageIO
import PDFKit
import UniformTypeIdentifiers
@testable import MutatisCore

@Suite("编辑引擎")
struct EditEngineTests {

    func makeTempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("mutatis-edit-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func makePNG(_ url: URL, width: Int, height: Int, red: CGFloat, green: CGFloat, blue: CGFloat) throws {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: nil, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { throw ConversionError.engine("测试图片创建失败") }
        ctx.setFillColor(CGColor(red: red, green: green, blue: blue, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        guard let image = ctx.makeImage() else { throw ConversionError.engine("测试图片创建失败") }
        try ImageIOEngine.write(image: image, type: .png, properties: [:], destination: url)
    }

    func makePDF(_ url: URL, pages: Int) throws {
        var box = CGRect(x: 0, y: 0, width: 200, height: 200)
        guard let consumer = CGDataConsumer(url: url as CFURL),
              let ctx = CGContext(consumer: consumer, mediaBox: &box, nil) else {
            throw ConversionError.engine("测试 PDF 创建失败")
        }
        for _ in 0..<pages {
            ctx.beginPDFPage(nil)
            ctx.setFillColor(CGColor(gray: 0.5, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: 100, height: 100))
            ctx.endPDFPage()
        }
        ctx.closePDF()
    }

    func makeNoisyJPEG(_ url: URL, width: Int, height: Int, quality: Double) throws {
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        var seed: UInt64 = 0x1234_5678_9ABC_DEF0
        for index in stride(from: 0, to: bytes.count, by: 4) {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let value = UInt8((seed >> 33) & 0xFF)
            bytes[index] = value
            bytes[index + 1] = value &+ 37
            bytes[index + 2] = value &* 3
            bytes[index + 3] = 255
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(
                width: width, height: height,
                bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
              ),
              let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw ConversionError.engine("测试 JPEG 创建失败")
        }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { throw ConversionError.engine("测试 JPEG 写入失败") }
    }

    func fileSize(_ url: URL) -> Int {
        ((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize) ?? 0
    }

    @Test("旋转图片：宽高对调、原文件不动")
    func rotateImage() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let source = dir.appendingPathComponent("sample.png")
        try makePNG(source, width: 40, height: 20, red: 0.8, green: 0.2, blue: 0.2)
        let outputs = try EditEngine.run(.rotate, files: [source], preferences: RadialPreferences())
        #expect(outputs.count == 1)
        #expect(outputs[0].lastPathComponent == "sample 旋转.png")
        let size = EditEngine.pixelSize(outputs[0])
        #expect(size?.width == 20)
        #expect(size?.height == 40)
        let original = EditEngine.pixelSize(source)
        #expect(original?.width == 40)
        #expect(original?.height == 20)
    }

    @Test("缩小图片：长边不超过设定值")
    func resizeImage() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let source = dir.appendingPathComponent("wide.png")
        try makePNG(source, width: 100, height: 50, red: 0.1, green: 0.4, blue: 0.2)
        var preferences = RadialPreferences()
        preferences.resizeEdge = 40
        let outputs = try EditEngine.run(.resize, files: [source], preferences: preferences)
        #expect(outputs.count == 1)
        #expect(outputs[0].lastPathComponent == "wide 40px.png")
        let size = EditEngine.pixelSize(outputs[0])
        #expect(size?.width == 40)
        #expect(size?.height == 20)
    }

    @Test("旋转 PDF：每一页 +90°")
    func rotatePDF() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let source = dir.appendingPathComponent("doc.pdf")
        try makePDF(source, pages: 2)
        let outputs = try EditEngine.run(.rotate, files: [source], preferences: RadialPreferences())
        #expect(outputs.count == 1)
        #expect(outputs[0].lastPathComponent == "doc 旋转.pdf")
        let document = PDFDocument(url: outputs[0])
        #expect(document?.pageCount == 2)
        #expect(document?.page(at: 0)?.rotation == 90)
        #expect(document?.page(at: 1)?.rotation == 90)
    }

    @Test("拆分 PDF：每页一份，命名递增")
    func splitPDF() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let source = dir.appendingPathComponent("doc.pdf")
        try makePDF(source, pages: 3)
        let outputs = try EditEngine.run(.splitPDF, files: [source], preferences: RadialPreferences())
        #expect(outputs.map(\.lastPathComponent) == ["doc-1.pdf", "doc-2.pdf", "doc-3.pdf"])
        #expect(outputs.allSatisfy { PDFDocument(url: $0)?.pageCount == 1 })
    }

    @Test("纵向拼接：同宽、按顺序叠起来")
    func stackImages() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let first = dir.appendingPathComponent("red.png")
        let second = dir.appendingPathComponent("blue.png")
        try makePNG(first, width: 20, height: 10, red: 0.9, green: 0.1, blue: 0.1)
        try makePNG(second, width: 40, height: 10, red: 0.1, green: 0.1, blue: 0.9)
        let outputs = try EditEngine.run(.stack, files: [first, second], preferences: RadialPreferences())
        #expect(outputs.count == 1)
        #expect(outputs[0].lastPathComponent == "red 拼接.png")
        let size = EditEngine.pixelSize(outputs[0])
        #expect(size?.width == 40)
        #expect(size?.height == 30)   // 红图按比例放大到 40×20，蓝图 40×10
    }

    @Test("压缩有噪点的 JPEG：生成更小的新文件")
    func compressJPEG() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let source = dir.appendingPathComponent("noise.jpeg")
        try makeNoisyJPEG(source, width: 200, height: 200, quality: 0.95)
        var preferences = RadialPreferences()
        preferences.compressQuality = 0.4
        let outputs = try EditEngine.run(.compress, files: [source], preferences: preferences)
        #expect(outputs.count == 1)
        #expect(outputs[0].lastPathComponent == "noise 压缩.jpeg")
        #expect(fileSize(outputs[0]) < fileSize(source))
    }

    @Test("压到指定大小以内")
    func shrinkJPEG() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let source = dir.appendingPathComponent("heavy.jpeg")
        try makeNoisyJPEG(source, width: 220, height: 220, quality: 0.95)
        var preferences = RadialPreferences()
        preferences.targetSizeKB = 30
        let outputs = try EditEngine.run(.shrink, files: [source], preferences: preferences)
        #expect(outputs.count == 1)
        #expect(outputs[0].lastPathComponent == "heavy 小于30 KB.jpeg")
        #expect(fileSize(outputs[0]) <= 30_000)
        #expect(fileSize(outputs[0]) > 0)
    }

    @Test("清除元数据：生成尺寸相同的新文件")
    func stripMetadata() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let source = dir.appendingPathComponent("photo.jpeg")
        try makeNoisyJPEG(source, width: 80, height: 60, quality: 0.8)
        let outputs = try EditEngine.run(.stripMetadata, files: [source], preferences: RadialPreferences())
        #expect(outputs.count == 1)
        #expect(outputs[0].lastPathComponent == "photo 清除信息.jpeg")
        let size = EditEngine.pixelSize(outputs[0])
        #expect(size?.width == 80)
        #expect(size?.height == 60)
    }

    @Test("不适用的文件：给出中文错误")
    func unsupportedInputs() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let text = dir.appendingPathComponent("note.txt")
        try "hello".write(to: text, atomically: true, encoding: .utf8)
        #expect(throws: ConversionError.self) {
            _ = try EditEngine.run(.rotate, files: [text], preferences: RadialPreferences())
        }
    }
}
