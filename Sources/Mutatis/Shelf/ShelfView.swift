import SwiftUI
import AppKit
import UniformTypeIdentifiers
import MutatisCore

/// Mutatis 的「暂存架」：一张等宽字体、细线分区的收件托盘卡片。
/// 只有一张卡片玻璃；文件是行而不是图标网格，底部是文字按钮而不是悬浮圆按钮。
struct ShelfView: View {
    @ObservedObject var model: ShelfModel
    let onClose: () -> Void
    @State private var targeted = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let cardWidth: CGFloat = 316

    var body: some View {
        VStack(spacing: 0) {
            header
            hairline
            contentArea
            statusLine
            hairline
            footerBar
        }
        .frame(width: cardWidth)
        .background {
            RadialGlassBackdrop(
                shape: RoundedRectangle(cornerRadius: 18, style: .continuous),
                tint: RadialPalette.ink.opacity(0.16),
                legibility: 0.42
            )
        }
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.50), .white.opacity(0.08), .white.opacity(0.22)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        }
        .padding(12)   // 给玻璃投影留一点位置
    }

    // MARK: 头部

    private var header: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(RadialPalette.accent)
                .frame(width: 4, height: 14)
            Text("暂存架")
                .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                .lineLimit(1)
                .fixedSize()
            if !model.files.isEmpty {
                Text("· \(model.files.count)")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            // 标题栏空白处可以拖动整个暂存架窗口。
            WindowDragArea()
                .frame(maxWidth: .infinity, minHeight: 24)

            if !model.files.isEmpty {
                // 拖动这只手 = 把全部文件一起拖出去。
                FileDragSource(files: { model.files }) {
                    Image(systemName: "hand.draw")
                        .font(.system(size: 11.5, weight: .medium))
                        .frame(width: 20, height: 20)
                }
                .frame(width: 20, height: 20)
                .help("把架子里全部文件一起拖出去")
            }

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("关闭暂存架（Esc）")
        }
        .padding(.horizontal, 14)
        .frame(height: 42)
    }

    private var hairline: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.10))
            .frame(height: 0.75)
    }

    // MARK: 列表 / 空状态

    private var contentArea: some View {
        ZStack {
            if model.files.isEmpty {
                VStack(spacing: 7) {
                    Image(systemName: "arrow.down.to.line")
                        .font(.system(size: 21, weight: .regular))
                        .foregroundStyle(targeted ? RadialPalette.accent : Color.secondary)
                    Text("把文件拖到这里")
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(targeted ? RadialPalette.accent : Color.primary.opacity(0.80))
                    Text("或从圆环里选「暂存架」")
                        .font(.system(size: 10, weight: .regular, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(model.files, id: \.self) { url in
                            ShelfRow(
                                url: url,
                                model: model,
                                selected: model.selection.contains(url)
                            )
                        }
                    }
                    .padding(.vertical, 4)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: model.files)
                }
                // 点空白处取消选择。
                .background(
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { model.selection.removeAll() }
                )
            }
        }
        .frame(height: 232)
        .background(targeted ? RadialPalette.accent.opacity(0.08) : Color.clear)
        .overlay {
            if targeted {
                Rectangle()
                    .strokeBorder(RadialPalette.accent.opacity(0.55), lineWidth: 1)
                    .padding(3)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: targeted)
        .onDrop(of: [UTType.fileURL], isTargeted: $targeted) { providers in
            model.load(providers)
            return true
        }
    }

    // MARK: 状态 / 提示行

    private var statusLine: some View {
        HStack(spacing: 6) {
            Text(model.flash ?? hint)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(model.flash == nil ? Color.secondary : RadialPalette.accent)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .animation(.easeOut(duration: 0.15), value: model.flash)
    }

    private var hint: String {
        if model.selection.count > 1 {
            return "已选 \(model.selection.count) 个 · 一起拖走"
        }
        if !model.files.isEmpty {
            return "拖出文件 · ⌘A 全选 · Esc 关闭"
        }
        return "可以直接从圆环选「暂存架」把文件放进来"
    }

    // MARK: 底部文字按钮行

    private var footerBar: some View {
        HStack(spacing: 14) {
            FooterButton(symbol: "square.and.arrow.up", title: "分享…") { view in
                ShelfShare.show(model.files, from: view)
            }
            FooterButton(symbol: "doc.on.doc", title: "复制全部") { _ in
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                pasteboard.writeObjects(model.files.map { $0 as NSURL })
                model.showFlash("已复制 \(model.files.count) 个文件")
            }
            Spacer(minLength: 0)
            FooterButton(symbol: "trash", title: "清空", destructive: true) { _ in
                if reduceMotion {
                    model.clear()
                } else {
                    withAnimation(.easeOut(duration: 0.16)) { model.clear() }
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 38)
        .disabled(model.files.isEmpty)
        .opacity(model.files.isEmpty ? 0.4 : 1)
    }
}

// MARK: - 底部文字按钮

private struct FooterButton: View {
    let symbol: String
    let title: String
    var destructive = false
    let action: (NSView?) -> Void

    @State private var hovering = false
    @State private var anchor = ViewAnchor()

    var body: some View {
        Button {
            action(anchor.view)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 10.5, weight: .medium))
                Text(title)
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
            }
            .foregroundStyle(
                hovering
                    ? (destructive ? Color.red : RadialPalette.accent)
                    : (destructive ? Color.secondary : Color.primary.opacity(0.85))
            )
            .contentShape(Rectangle())
            .background(AnchorView(anchor: anchor))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

// MARK: - 文件行

struct ShelfRow: View {
    let url: URL
    @ObservedObject var model: ShelfModel
    let selected: Bool
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 9) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                .resizable()
                .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 1) {
                Text(url.lastPathComponent)
                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(kindLabel)
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .tracking(0.6)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)
        }
        .padding(.leading, 12)
        .padding(.trailing, 10)
        .frame(height: 42)
        .contentShape(Rectangle())
        .background(selected ? RadialPalette.accent.opacity(0.14) : Color.primary.opacity(hovering ? 0.05 : 0))
        .overlay(alignment: .leading) {
            if selected {
                Rectangle()
                    .fill(RadialPalette.accent)
                    .frame(width: 2)
            }
        }
        // AppKit 层接收点击 / 拖出：一次能把选中的多个文件按顺序一起拖走。
        .overlay(
            FileDragSource(
                files: { model.filesToDrag(startingAt: url) },
                onClick: { model.click(url, modifiers: $0) },
                onDoubleClick: { NSWorkspace.shared.open(url) },
                menu: { menu() }
            ) { Color.clear }
        )
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.10), value: hovering)
        .animation(.easeOut(duration: 0.10), value: selected)
        .help(url.path)
    }

    private var kindLabel: String {
        let kind = Format.from(url: url)?.displayName ?? url.pathExtension.uppercased()
        return kind.uppercased()
    }

    private func menu() -> NSMenu {
        let menu = NSMenu()
        let files = model.filesToDrag(startingAt: url)
        menu.addItem(MenuAction("打开") { files.forEach { NSWorkspace.shared.open($0) } })
        menu.addItem(MenuAction("在访达中显示") { NSWorkspace.shared.activateFileViewerSelecting(files) })
        menu.addItem(MenuAction("复制路径") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(files.map(\.path).joined(separator: "\n"), forType: .string)
        })
        menu.addItem(.separator())
        menu.addItem(MenuAction(files.count > 1 ? "从暂存架移除这 \(files.count) 个" : "从暂存架移除") { [model] in
            files.forEach { model.remove($0) }
        })
        return menu
    }
}
