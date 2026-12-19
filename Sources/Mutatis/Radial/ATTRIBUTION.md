# 第三方代码署名

`ShakeDetector.swift`、`GlobalHotKey.swift`、`FloatingPanel.swift`、
`RadialMenuController.swift` 的交互流程来自对 **SATF** 的改编
（https://github.com/tran-minh-khoi/SATF），MIT License，Copyright (c) 2026 Tran Minh Khoi。

`Sources/Mutatis/Shelf/` 与 `Sources/MutatisCore/Engines/EditEngine.swift` 也参考了 SATF 的对应实现。

完整许可与改编清单见仓库根目录的 `THIRD_PARTY_NOTICES.md`。
本目录的代码已按 Mutatis 的需求重写：简体中文文案、MutatisCore 转换路由、
安全三角区（三角形扇）、单块液态玻璃底 + 轻量矢量分片、流畅动画等。
