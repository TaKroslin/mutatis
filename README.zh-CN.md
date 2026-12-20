# MUTATIS

**Change, as it should be.**（改变，本该如此。）

一个小而克制的原生 macOS 文件转换器 —— 本地优先、随手唤起，为你真正会反复用到的流程而设计。拖入文件，晃一晃鼠标，选一颗玻璃珠，松手。不上传、不要账号、不用开浏览器标签页。

<p>
  <img alt="macOS 27+" src="https://img.shields.io/badge/macOS-27%2B-111111?logo=apple&logoColor=white">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&logoColor=white">
  <img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-2F6B4E">
  <img alt="Version v1.3.0" src="https://img.shields.io/badge/release-v1.3.0-0E3B2E">
</p>

[English](README.md) · [简体中文](README.zh-CN.md) · [截图](#截图) · [安装](#安装) · [Releases](https://github.com/TaKroslin/mutatis/releases)

---

## 简介

MUTATIS 是一个原生 macOS 文件转换应用，支持常见图片、文档、音频和视频格式之间的转换。它源于一个很小但反复出现的烦恼：只想转一个文件的格式，却要打开浏览器、找一个在线转换网站、上传私密文件、排队等待，然后再下载回来。而桌面转换器往往又有付费升级弹窗和杂乱的工具栏，体验也好不了多少。

MUTATIS 选择了另一条路。它是一个 Swift / SwiftUI + AppKit 应用，界面刻意保持小型：

- **默认本地处理。** 转换在你的 Mac 上完成。MUTATIS 不包含任何联网代码，没有遥测、账号，也没有上传路径。少数格式会调用你自己安装的本地命令行引擎（见[技术栈](#技术栈)），它们同样在本机运行。
- **像 macOS 应用一样工作的文件队列。** 从访达添加文件，为单个文件或选中的一组文件设置目标格式，拖动排序、撤销、开始转换、查看元数据、快速查看、在访达中显示结果。已有文件永远不会被覆盖：重名会自动加编号。
- **不只是菜单的快捷触发。** 拖着文件时晃一晃鼠标（或按全局快捷键），光标旁会浮现一圈悬浮的液态玻璃小圆球。先选分类；选中后这一圈会收缩，下一层的目标圆球再 Q 弹地展开。一次手势，一个决定。
- **格式转换之外的小工具。** 旋转、缩放、压缩、压到指定大小内、清除元数据、纵向拼接图片；旋转或拆分 PDF；复制文件到剪贴板；把文件放进悬浮暂存架，稍后一起拖走。这些全部在本机完成。

界面文案目前是简体中文。项目原名 Conv；v1.3 是它启用 MUTATIS 新名字与新标志后的第一个公开版本。

## 截图与动图

以下画面均来自实际运行的 MUTATIS 1.3.0（macOS 27，深色外观），使用的是合成示例文件。圆环与暂存架为了清晰起见显示在一块纯色墨绿背景上；不包含任何桌面内容或个人文件。

### 摇一摇圆环 —— 实机循环动图

![摇一摇圆环动图：分类圈收缩，格式圆球 Q 弹展开，JPEG 被选中，移回 Hub 后分类圈弹回来](docs/screenshots/radial-demo.gif)

*30 fps GIF，录制自运行中的应用（800×829，约 5 秒，循环播放）。第一层（图片 / 文档 / 编辑 / 复制 / 暂存架）向 Hub 收缩；「图片」的目标圆球带弹簧回弹地展开；悬停 JPEG 时它变墨绿；指针移回圆心 Hub 后，分类圈以同样的 Q 弹回弹回来。画面中的光标对应应用演示用的指针轨迹。*

| 主窗口 | 转换结果 |
|---|---|
| ![Mutatis 主窗口](docs/screenshots/main-window.png) | ![两个文件已转换为 PDF](docs/screenshots/conversion-result.png) |

![已收集文件的暂存架](docs/screenshots/shelf.png)

*暂存架：从不同位置收集文件，一次拖走选中的整组，分享或复制。*

截图说明见 [docs/screenshots/README.md](docs/screenshots/README.md)。

## 功能

### 转换
- 图片格式：HEIC、JPEG、PNG、TIFF、BMP、GIF、AVIF、JPEG 2000；安装 ImageMagick 后还可输出 WebP、JPEG XL、ICO、PSD。支持多张图片合成一个 PDF；图片或 PDF 可通过 Apple Vision OCR 转 TXT。
- PDF：按 72 / 150 / 300 DPI 逐页转 PNG / JPEG / TIFF；提取文字层转 TXT；OCR 转 TXT；多份 PDF 合并为一份。
- 文本：Markdown、纯文本、HTML、RTF → PDF（自写 CoreText 分页与 Markdown 渲染器）。
- Office：DOCX、DOC、XLSX、XLS、PPTX、PPT、ODT、ODS → PDF，使用本机安装的 LibreOffice（`soffice --headless`）。
- 音频：M4A、MP3、WAV、AAC、FLAC、OGG、Opus、AIFF。M4A 使用 AVFoundation；其他格式在装有 ffmpeg 时使用 ffmpeg。
- 视频：MP4、MOV、MKV、WebM、AVI、M4V、TS。AVFoundation 原生导出 MP4 / MOV / M4V，并可从视频提取音轨为 M4A；ffmpeg 负责 MP3 / WAV / AAC / FLAC / OGG / Opus / AIFF，以及 AVFoundation 不能写出的容器（MKV、WebM、AVI、TS）。
- 混合批次会按源类型分组，各自路由到同一个目标格式。
- 每个文件可以有独立的目标格式：底部选择器可「应用到所选」或应用到全部；行内右键菜单可以直接给单个文件设格式。
- 同一个二进制内置无头 CLI：`Mutatis --convert <file...> --to <ext> [--out <dir>]`、`--targets`、`--list`、`--version`、`--help`。

### 摇一摇圆环 —— 一次只显示一层
- 按住一个或多个文件拖动时**晃一晃鼠标**，或按**全局快捷键**（默认 `⌥⇧空格`，可在设置中自行录制）。
- 指针旁出现一圈悬浮的**液态玻璃小圆球**，中间的圆角方形 Hub 显示文件图标。第一层是分类：图片、文档、音频、视频、电子书（视文件类型出现）、**编辑**、**复制**、**暂存架**。
- 移到某个分类上，**这一圈会向 Hub 收缩**，随后下一层的目标小圆球用欠阻尼弹簧从中心长出来并回弹（延迟 0.09s，`spring(response: 0.48, dampingFraction: 0.55)`）。悬停单颗圆球时会轻轻弹一下（1.08 倍，`spring(0.28, 0.55)`），变成墨绿色并带触感反馈。
- 在目标上松手即执行。把指针**移回圆心 Hub**，分类圆球会 Q 弹回来，可以重新选分类。
- **复制**和**暂存架**是第一层的直接动作 —— 在它们上面松手就会执行，不需要进入第二层。
- **安全三角区：** 从分类斜着移向外层目标时，以锚点为顶点、当前分类目标圆弧为底的整片扇形区域会保持当前分类不切换，即使指针途中扫过别的分类扇区也不会误选。只有指针对着一个当前分类没有目标的方向时，才切换到新的内部分类；回到圆心则重置到分类层。目标之间有约 4pt 的角度滞回，压线抖动不会反复切换。
- 1.3 起**不再显示底部提示方框**：圆环本身已经足够清楚；工作时只有 Hub 变成进度指示。
- 设置 → 摇一摇圆环：可开关摇一摇、调灵敏度（1–10）、要求按住某个修饰键、开关全局快捷键，并录制新的快捷键。

### 编辑动作（始终另存新文件）
- **旋转 90°** —— 图片以及 PDF 的每一页。
- **缩放** —— 把图片长边缩到设定值；只缩不放。
- **压缩** —— 按选定质量重新编码；只有结果比原文件更小才会保留。
- **压到 … 以内** —— 迭代寻找能在大小限制内的质量，必要时继续缩小尺寸；无损输入在此动作中会写成 JPEG。
- **清除元数据** —— 去掉 EXIF / GPS / 相机信息，同时保留方向。
- **纵向拼接** —— 多张图片按队列顺序拼成一张长图。
- **拆分 PDF** —— 每页一份 PDF。
- 可编辑图片格式：PNG、JPEG、TIFF、HEIC、BMP、GIF、AVIF、JPEG 2000；其中有损格式为 JPEG、HEIC、AVIF、JPEG 2000。其他文件会被跳过，或用中文说明原因。
- 大小与质量在「设置 → 编辑动作」里调整：压缩质量档位（0.80 / 0.65 / 0.45）、目标长边（1080–3840 px）、大小目标（500 KB–5 MB）。

### 复制与暂存架
- **复制**把选中的文件以文件 URL 的形式放进系统剪贴板。
- **暂存架**是一个悬浮玻璃面板，只收集文件引用（绝不移动或复制原文件）。新文件排在最前，重复文件会去重。
- 单击选中，`⌘` 点按加选 / 取消，`⇧` 点选连续范围，`⌘A` 全选，`Delete` 移除，`Esc` 关闭（关闭后暂存架内容保留）。
- 拖动一个已选中的行会把整组选中文件按暂存架顺序一起拖出去；标题栏的手形图标可一次拖走全部。双击打开；右键菜单可打开、在访达中显示、复制路径或移除。
- 底部操作：分享…（系统分享面板）、复制全部、清空。
- 入口：圆环里的「暂存架」圆球，菜单栏图标，或**没有拖动文件时**按全局快捷键。

### 队列与主窗口
- 单个原生 macOS 窗口，带工具栏（`+`、`−`、检查器、设置）、可拖放的空状态和原生内嵌 `List`。
- 多选、拖动排序、Delete 移除、`⌘Z` 撤销最多 20 步队列操作、`⇧⌘K` 带确认地清空。
- 输出位置：与源文件同目录（默认）、固定文件夹、或每次询问。已有文件不会被覆盖，重名会生成 `名称 2.ext`。
- 记住的偏好：目标格式、图片质量、PDF DPI、OCR 语言、输出策略与目录、图片长边上限。
- 检查器显示真实元数据（图片尺寸 / DPI / 色彩模型；PDF 页数与页面尺寸；视频时长 / 尺寸 / 帧率 / 编码；音频采样率 / 声道 / 码率）；读不到的项不显示。
- 对选中文件或检查器里的文件使用快速查看（`Space`）；`⌘↩` 或 `⌘R` 开始 / 重复转换。
- 菜单栏附加项：打开 / 收起暂存架、打开主窗口、设置、退出。关闭主窗口后 MUTATIS 继续留在菜单栏。

### 通知与系统集成
- 转换完成、编辑完成、失败和已复制的提示使用 **macOS 系统通知**（`UserNotifications`）：横幅可以直接划走，或在通知中心清除。点击完成通知会在访达中显示生成的文件。MUTATIS 在前台时也会显示横幅。首次启动会请求通知权限。
- MUTATIS 有正常的 Dock 图标，同时也有菜单栏项。
- 界面语言：目前仅有简体中文（还没有 `.lproj` 本地化）；代码和技术元数据使用拉丁格式名。

## 支持的格式

下表对应 [`Format.swift`](Sources/MutatisCore/Format.swift) 中的 `CapabilityMatrix`。单个输入文件不会提供「同格式」目标。可选引擎只在本地检测到可用时才出现。

| 输入 | 输出 | 引擎 |
|---|---|---|
| 图片：HEIC、JPEG、PNG、TIFF、BMP、GIF、AVIF、JPEG 2000 | 同一组原生图片格式、PDF、TXT（OCR） | ImageIO、PDF 上下文、Vision |
| 图片：WebP、JPEG XL、ICO、PSD | 原生图片输出、PDF、TXT（OCR）；安装 ImageMagick 时还能输出 WebP / JPEG XL / ICO / PSD | ImageIO 读取；ImageMagick 可选 |
| PDF | PNG、JPEG、TIFF（每页一张）、TXT（文字层）、TXT（OCR）；多份 PDF 可合并 | PDFKit、CoreGraphics、Vision |
| 文本：Markdown、TXT、HTML、RTF | PDF | CoreText（`.md` 使用自写 Markdown 渲染器） |
| Office：DOCX、DOC、XLSX、XLS、PPTX、PPT、ODT、ODS | PDF | LibreOffice `soffice --headless`（可选） |
| 电子书：EPUB、MOBI、AZW3 | 另一种电子书格式（EPUB / MOBI / AZW3） | calibre `ebook-convert`（可选） |
| 音频：M4A、MP3、WAV、AAC、FLAC、OGG、Opus、AIFF | M4A 走 AVFoundation；MP3 / WAV / AAC / FLAC / OGG / Opus / AIFF 走 ffmpeg | AVFoundation；ffmpeg 可选 |
| 视频：MP4、MOV、M4V | MP4 / MOV / M4V；**M4A**（提取音轨） | AVFoundation |
| 视频：MP4、MOV、MKV、WebM、AVI、M4V、TS | MP4 / MOV / M4V；M4A（提取音轨）；MKV / WebM / AVI / TS 及其他音频目标需要 ffmpeg | AVFoundation；ffmpeg 可选 |

设计上不支持：PDF → Office、音频 → 视频、目录递归、云端上传。

## 技术栈

- **语言 / 工具链：** Swift 6.0 package（`swift-tools-version: 6.0`），target 使用 Swift 5 语言模式；SwiftPM；平台 `macOS("27.0")`；macOS 27 SDK。
- **界面：** SwiftUI（`Window`、`Settings`、`List`、`Form`、`Canvas`、`GlassEffectContainer`、`glassEffect(...)`、`GlassButtonStyle`），AppKit（`NSApplicationDelegate`、`NSPanel`、`NSStatusItem`、`NSEvent`、`NSPasteboard`、`NSWorkspace`、`NSSharingServicePicker`、`NSGlassEffectView` / `NSGlassEffectContainerView` 用于拖入覆盖层）。
- **Apple 框架：** Foundation、CoreGraphics、ImageIO、PDFKit、CoreText、Vision（`VNRecognizeTextRequest`）、AVFoundation（`AVAssetExportSession`）、UniformTypeIdentifiers、UserNotifications、Carbon.HIToolbox（全局快捷键注册）、Quartz（Quick Look）、Combine。
- **可选本地命令行引擎**（不随应用打包、不会下载；只在 `/opt/homebrew/bin`、`/usr/local/bin`、`/usr/bin`、`/bin` 中检测到已安装时作为子进程调用）：FFmpeg、LibreOffice、ImageMagick、calibre。`pandoc` 只被冒烟测试脚本用来生成示例 EPUB（如果存在）。
- **构建工具：** `scripts/build.sh`（release 构建、组装 app、用 Xcode 的 `ictool` 从 Icon Composer 文档渲染图标、ad-hoc 签名）、`scripts/make-dmg.sh`（DMG、ZIP、SHA-256 校验和）、`scripts/smoke.sh`（用应用二进制的 CLI 模式做真实转换冒烟测试）。
- **依赖：** SwiftPM 没有声明任何包依赖，没有 `Package.resolved`，没有随仓库附带的第三方源码。摇一摇圆环的交互、暂存架和部分编辑引擎改编自 SATF（MIT）—— 详见[第三方致谢](#第三方致谢)。

## 安装

### 预编译发布版

从 [GitHub Releases](https://github.com/TaKroslin/mutatis/releases) 下载最新发布：

- `MUTATIS-1.3.0-macOS.dmg` —— 打开后把 **Mutatis** 拖进 Applications。
- `MUTATIS-1.3.0-macOS.zip` —— 解压后把 `Mutatis.app` 移到 Applications。
- `SHA256SUMS.txt` —— 在下载目录运行 `shasum -a 256 -c SHA256SUMS.txt` 校验。

要求：**macOS 27 或更高版本**；发布件为 Apple Silicon（arm64）构建，在 macOS 27.3 上验证。

**签名 / 公证：** 发布件是 **ad-hoc 签名**（启用 hardened runtime），**没有 Developer ID 签名，也没有经过 Apple 公证**。因此在另一台 Mac 上首次打开时可能被 Gatekeeper 拦截。确认 SHA-256 校验和之后，你可以在 **系统设置 → 隐私与安全性 → 仍要打开** 中明确允许它（或自行执行 `xattr -dr com.apple.quarantine /Applications/Mutatis.app`）。只运行你信任的构建。MUTATIS 不会请求网络访问。

可选引擎（Office → PDF 需要 LibreOffice；MP3 / FLAC / MKV / WebM 等非原生音视频目标需要 ffmpeg；WebP / JPEG XL / ICO / PSD 输出需要 ImageMagick；电子书需要 calibre）不随应用分发。请用 Homebrew 或从各自官网安装；MUTATIS 启动时会自动检测。

### 从源码构建

要求：macOS 27、Xcode 26 或更新版本（包含 macOS 27 SDK；可选图标步骤需要 Xcode 中 Icon Composer 的 `ictool`；仓库也包含 CoreGraphics 回退图标模板）。不需要下载任何第三方包。

```bash
git clone https://github.com/TaKroslin/mutatis.git
cd mutatis
swift build                    # 调试构建
swift test                     # 61 个 Swift Testing 单元测试
scripts/build.sh               # release app：out/Mutatis.app（含图标与 ad-hoc 签名）
scripts/smoke.sh               # 用已构建的 app 二进制做无头转换冒烟测试
scripts/make-dmg.sh            # 生成 out/MUTATIS-1.3.0-macOS.dmg、.zip 与 out/SHA256SUMS.txt
```

如果 `scripts/build.sh` 找不到 `ictool`，会退回 `scripts/make-icon.swift` 和 `Resources/AppIcon-Fallback.png`；开发者打包使用 Icon Composer 的 `ictool`。

### 命令行用法

应用二进制同时是无头 CLI（适合自动化与冒烟测试）：

```bash
out/Mutatis.app/Contents/MacOS/Mutatis --convert a.heic --to jpeg
out/Mutatis.app/Contents/MacOS/Mutatis --convert a.pdf --to png --dpi 300
out/Mutatis.app/Contents/MacOS/Mutatis --targets a.png a.md
out/Mutatis.app/Contents/MacOS/Mutatis --list
out/Mutatis.app/Contents/MacOS/Mutatis --version
```

加 `--out <dir>` 指定输出目录，`--quality 0.9` 指定有损目标的质量。每条输出路径打印一行。

## 隐私

- **不上传、不要账号、不做分析、没有遥测。** 源码中没有任何 URLSession / 网络客户端或服务器端点；文件转换由 Apple 系统框架和可选的本地 CLI 进程完成。
- 文件不会通过 MUTATIS 离开本机。Office 临时配置目录（`/tmp/mutatis-lo-profile`）和合并 PDF 时使用的中间文件都留在本地并在完成后清理。
- 通知横幅包含输出文件名和目标文件夹名，以便点击后在访达中显示；通知的投递由 macOS 处理。
- 外部引擎是你自行安装的普通本地可执行文件，可能有与 MUTATIS 无关的自身行为或网络功能。MUTATIS 只带明确的输入/输出路径调用它们，不向任何服务器发送文件。
- 检查器只读取你添加的文件的元数据。

## 第三方致谢

MUTATIS 的摇一摇圆环代码路径、暂存架和部分编辑引擎改编自 Tran Minh Khoi 的 **SATF**（MIT License）—— 不只是灵感来源。原始版权声明与完整 MIT 许可文本保留在 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 以及各源码头注释中。没有随仓库附带其他第三方源码。

安装后才会调用的可选外部工具（不随 MUTATIS 分发）：

| 项目 | 仓库 | 许可证（请以上游为准） | 用途 |
|---|---|---|---|
| SATF | https://github.com/tran-minh-khoi/SATF | MIT（Copyright © 2026 Tran Minh Khoi） | 改编：摇一摇检测、全局热键、悬浮面板基础、圆环交互流程、暂存架模型 / 拖出结构、编辑动作思路 |
| FFmpeg | https://github.com/FFmpeg/FFmpeg | 默认 LGPL-2.1+；`--enable-gpl` 构建为 GPL-2.0+ | 非原生音频输出、其他视频容器、提取音轨 |
| LibreOffice | https://github.com/LibreOffice/core | MPL-2.0（部分组件为其他许可；见 `COPYING.MPL`、`COPYING`、`COPYING.LGPL`） | 通过 `soffice --headless` 把 Office / ODF 转 PDF |
| ImageMagick | https://github.com/ImageMagick/ImageMagick | ImageMagick License | 把图片与 PDF 输出为 WebP / JPEG XL / ICO / PSD |
| calibre | https://github.com/kovidgoyal/calibre | GPL-3.0 | 通过 `ebook-convert` 转换 EPUB / MOBI / AZW3 |
| pandoc（仅测试） | https://github.com/jgm/pandoc | GPL-2.0-or-later（见上游） | 存在时，`scripts/smoke.sh` 用它生成示例 EPUB |

详细审计（版本、用途、改动、SATF 完整 MIT 文本与许可证说明）见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。

## 许可证

MUTATIS 以 **MIT License** 发布 —— 见 [LICENSE](LICENSE)。Copyright © 2026 Takion Kroslin。

第三方组件仍遵循各自的许可证，如上所述。SATF 是 MIT；可选外部工具不属于本仓库或其发布件。

## 限制与路线图

**当前限制（1.3.0 已确认）：**
- 仅支持 macOS 27；发布件为 arm64。没有 Developer ID 签名，也没有公证（见「安装」）。
- 可选引擎不随应用打包；缺少它们时，对应格式会从格式选择器和圆环中隐藏。安装在非标准路径时可能检测不到。
- M4A 输出始终走 AVFoundation；当 AVFoundation 无法读取某个容器时，没有专门针对 M4A 的 ffmpeg 回退。
- 不支持 PDF → Office、音频 → 视频、目录递归、云同步。
- 界面只有简体中文。应用在 macOS 27.3 上构建和测试；没有自动化 UI 测试（转换核心有 61 个单元测试和 CLI 冒烟测试集；部分 UI 路径通过自检环境变量验证）。
- 摇一摇检测只响应那些把文件 URL 放到 `NSPasteboard(name: .drag)` 的应用（访达及大多数文件管理器）。少数第三方应用使用自定义拖拽类型，可能不生效。
- 编辑只支持列出的图片格式；WebP / JPEG XL / ICO / PSD 输入可通过 ImageIO / ImageMagick 转换，但圆环里不能编辑。动图 GIF 的编辑动作不会保留动画。

**可能的未来工作（尚未实现）：** Developer ID 签名与公证、更多界面语言、应用内引擎安装助手、编辑动作的细粒度撤销、更多 PDF 编辑功能。这些只是想法 —— 不属于 1.3.0。

## 参与贡献

欢迎报告问题与聚焦的 pull request。请先阅读 [CONTRIBUTING.md](CONTRIBUTING.md)。简单来说：用上面的命令构建和测试，把核心逻辑留在可测试的 `MutatisCore`，为路由 / 编辑改动添加测试，改编第三方代码时保留第三方声明。所有贡献均按仓库的 MIT 许可证接受。

## 更新日志

见 [CHANGELOG.md](CHANGELOG.md)。更早的公开版本（v1.0.0 与 v1.1.0）以原 **Conv** 名称发布；v1.3.0 是第一个 MUTATIS 版本。

## 项目结构

```
Sources/MutatisCore/          纯逻辑，无 UI
  Format.swift                格式模型、CapabilityMatrix、路由
  Converter.swift             分组执行与进度
  Job.swift                   任务模型、转换选项、输出命名
  RadialPlan.swift            圆环分类、编辑动作、复制 / 暂存架计划
  RadialHover.swift           圆环几何、安全三角区（扇形）、滞回、悬停状态机
  Engines/                    ImageIO、PDF、TextPDF、Vision OCR、Media、CLI、EditEngine
Sources/Mutatis/              SwiftUI 界面与 CLI 入口
  MutatisApp.swift            应用入口、菜单栏、AppDelegate、摇一摇 / 热键接线
  AppModel.swift              队列与偏好
  Views/                      主窗口、控制条、检查器、设置
  Radial/                     摇一摇检测、玻璃珠圆环、快捷键录制、系统通知
  Shelf/                      暂存架模型、悬浮面板、拖出 / 分享
Tests/MutatisCoreTests/       61 个 Swift Testing 测试
scripts/                      图标、构建、DMG/ZIP 打包、冒烟测试
Resources/                    Info.plist、Icon Composer 图标文档、回退图标
docs/screenshots/             运行中应用的真实截图
THIRD_PARTY_NOTICES.md        第三方审计与许可证声明
```

## 关于名字

*Mutatis mutandis* —— “在做出必要改动之后”。这句话很适合一个全部工作就是「改变一件事，同时保持其他一切完整」的工具。**Change, as it should be.**
