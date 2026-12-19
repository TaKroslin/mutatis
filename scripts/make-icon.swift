#!/usr/bin/env swift
// 备用图标：没有 Icon Composer（ictool）时，用 Mutatis 的 1024 模板图生成 AppIcon.iconset。
// 正常构建仍走 scripts/make-icon.sh 的官方 Icon Composer 管线（Resources/AppIcon.icon）。
import AppKit
import Foundation

let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.iconset"
let outputDir = URL(fileURLWithPath: outputPath, isDirectory: true)
try? FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let templateURL = root.appendingPathComponent("Resources/AppIcon-Fallback.png")
guard let source = NSImage(contentsOf: templateURL) else {
    FileHandle.standardError.write(Data("找不到图标模板：\(templateURL.path)\n".utf8))
    exit(1)
}

let specs: [(name: String, pixels: Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
]

for spec in specs {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: spec.pixels,
        pixelsHigh: spec.pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { continue }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high
    source.draw(
        in: NSRect(x: 0, y: 0, width: spec.pixels, height: spec.pixels),
        from: .zero,
        operation: .copy,
        fraction: 1
    )
    NSGraphicsContext.restoreGraphicsState()
    if let data = rep.representation(using: .png, properties: [:]) {
        try? data.write(to: outputDir.appendingPathComponent(spec.name))
    }
}
print("已用 Resources/AppIcon-Fallback.png 生成 \(specs.count) 张图标 → \(outputPath)")
