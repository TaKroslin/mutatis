import SwiftUI
import MutatisCore

/// 设置：系统 Form（grouped），和「系统设置」一致的观感
struct SettingsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var radial = RadialSettings.shared

    var body: some View {
        Form {
            Section("输出位置") {
                Picker("保存到", selection: Binding(
                    get: { model.outputMode },
                    set: { model.outputMode = $0 }
                )) {
                    ForEach(OutputMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
                if model.outputMode == .fixedFolder {
                    HStack {
                        Text(model.options.outputDirectory?.path ?? "尚未选择文件夹")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button("选择…") { model.chooseOutputDirectory() }
                            .controlSize(.small)
                    }
                }
            }

            Section("图片") {
                Picker("长边上限", selection: Binding(
                    get: { model.options.maxEdge ?? 0 },
                    set: { model.options.maxEdge = $0 == 0 ? nil : $0 }
                )) {
                    Text("原始").tag(0)
                    Text("2048 px").tag(2048)
                    Text("4096 px").tag(4096)
                }
                Picker("PDF 渲染分辨率", selection: Binding(
                    get: { model.options.pdfDPI },
                    set: { model.options.pdfDPI = $0 }
                )) {
                    Text("72 DPI").tag(72)
                    Text("150 DPI").tag(150)
                    Text("300 DPI").tag(300)
                }
            }

            Section("OCR") {
                Picker("识别语言", selection: Binding(
                    get: { model.options.ocrLanguages.joined(separator: "+") },
                    set: { model.options.ocrLanguages = $0.components(separatedBy: "+") }
                )) {
                    Text("中文 + 英文").tag("zh-Hans+en-US")
                    Text("仅中文").tag("zh-Hans")
                    Text("仅英文").tag("en-US")
                }
            }

            Section("转换引擎") {
                engineRow("系统框架", detail: "ImageIO · PDFKit · Vision · AVFoundation", ok: true)
                engineRow("LibreOffice", detail: ToolLocator.libreOffice?.path ?? "未安装（Office → PDF 不可用）",
                          ok: model.tools.hasLibreOffice)
                engineRow("ffmpeg", detail: ToolLocator.find("ffmpeg")?.path ?? "未安装（MP3/FLAC/WebM 不可用）",
                          ok: model.tools.hasFFmpeg)
                engineRow("ImageMagick", detail: ToolLocator.find("magick")?.path ?? "未安装（WebP/JPEG XL 不可用）",
                          ok: model.tools.hasMagick)
                engineRow("calibre", detail: ToolLocator.find("ebook-convert")?.path ?? "未安装（电子书不可用）",
                          ok: model.tools.hasEbookConvert)
            }

            Section("摇一摇圆环") {
                Toggle("拖动文件时摇一摇，唤出转换圆环", isOn: $radial.shakeEnabled)

                Picker("摇一摇时要按住", selection: $radial.shakeModifier) {
                    ForEach(ShakeModifier.allCases) { modifier in
                        Text(modifier.label).tag(modifier)
                    }
                }

                HStack(spacing: 8) {
                    Text("灵敏度")
                    Slider(
                        value: Binding(
                            get: { Double(radial.shakeLevel) },
                            set: { radial.shakeLevel = Int($0.rounded()) }
                        ),
                        in: 1...10,
                        step: 1
                    )
                    Text("\(radial.shakeLevel)")
                        .font(.system(.caption, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 20, alignment: .trailing)
                }
                Text("1 最灵敏（每下摆动 20 pt），10 需要更用力（56 pt）；0.9 秒内要来回换向 3–5 次。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Toggle("启用全局快捷键", isOn: $radial.hotKeyEnabled)
                HStack(spacing: 10) {
                    Text("唤起圆环的快捷键")
                    Spacer()
                    ShortcutRecorder(settings: radial)
                        .disabled(!radial.hotKeyEnabled)
                        .opacity(radial.hotKeyEnabled ? 1 : 0.45)
                }
                if let error = radial.hotKeyError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                Text("点上面的快捷键按钮，然后按下新的组合键（至少带一个 ⌘ / ⌃ / ⌥ / ⇧；Esc 取消）。拖着文件时按 \(radial.hotKey.display) 直接唤出圆环；没在拖文件时按它会打开 / 收起暂存架。圆环和暂存架打开时按 Esc 关闭。圆环的转换 / 编辑结果跟随上面的输出位置（「每次询问」时写到源文件旁）。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Text("圆环内圈除了转换分类，还有「编辑」「复制」「暂存架」：复制和暂存架移到内圈那一片松手即可；编辑会展开外圈动作。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section("编辑动作") {
                Picker("压缩图片质量", selection: $radial.compressChoice) {
                    ForEach(CompressChoice.allCases) { choice in
                        Text(choice.label).tag(choice)
                    }
                }
                Picker("「缩到 …px」的长边", selection: $radial.resizeEdge) {
                    ForEach(RadialSettings.resizeChoices, id: \.self) { edge in
                        Text("\(edge) px").tag(edge)
                    }
                }
                Picker("「压到 …内」的目标", selection: $radial.targetSizeKB) {
                    ForEach(RadialSettings.targetSizeChoices, id: \.self) { size in
                        Text(EditAction.sizeLabel(size)).tag(size)
                    }
                }
                Text("圆环里的编辑动作（旋转、缩放、压缩、清除元数据、纵向拼接、拆分 PDF）都另存新文件，不改原文件。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                Text("MUTATIS 1.3.0 · 所有转换都在本机完成")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 440, height: 700)
    }

    private func engineRow(_ name: String, detail: String, ok: Bool) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Image(systemName: ok ? "checkmark.circle.fill" : "minus.circle")
                .foregroundStyle(ok ? .green : .secondary)
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
        }
    }
}
