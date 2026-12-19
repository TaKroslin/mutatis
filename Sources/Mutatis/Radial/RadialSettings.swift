import Foundation
import AppKit
import MutatisCore

/// 摇一摇需要按住的修饰键。
enum ShakeModifier: String, CaseIterable, Identifiable {
    case none, shift, option, control, command

    var id: String { rawValue }

    var label: String {
        switch self {
        case .none: return "不用按键"
        case .shift: return "⇧ Shift"
        case .option: return "⌥ Option"
        case .control: return "⌃ Control"
        case .command: return "⌘ Command"
        }
    }

    var flag: NSEvent.ModifierFlags? {
        switch self {
        case .none: return nil
        case .shift: return .shift
        case .option: return .option
        case .control: return .control
        case .command: return .command
        }
    }
}

/// 灵敏度 → 每一下摆动的距离与需要的换向次数。
enum ShakeCurve {
    static let range = 1...10
    static let `default` = 5

    /// 每一下至少要摆动多少点：20 … 56
    static func minSwing(_ level: Int) -> CGFloat {
        CGFloat(20 + (clamped(level) - 1) * 4)
    }

    /// 0.9 秒内需要换向几次
    static func reversals(_ level: Int) -> Int {
        let level = clamped(level)
        return level <= 3 ? 3 : level <= 7 ? 4 : 5
    }

    private static func clamped(_ level: Int) -> Int {
        min(max(level, range.lowerBound), range.upperBound)
    }
}

/// 「压缩图片」的三档质量。
enum CompressChoice: String, CaseIterable, Identifiable {
    case light, balanced, strong

    var id: String { rawValue }

    var label: String {
        switch self {
        case .light: return "轻（画质最好）"
        case .balanced: return "均衡"
        case .strong: return "强（最小）"
        }
    }

    var quality: Double {
        switch self {
        case .light: return 0.8
        case .balanced: return 0.65
        case .strong: return 0.45
        }
    }
}

/// 摇一摇圆环的偏好设置（存 UserDefaults，键名沿用 Mutatis 前缀）。
final class RadialSettings: ObservableObject {
    static let shared = RadialSettings()

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let shakeEnabled = "mutatis.radial.shakeEnabled"
        static let shakeLevel = "mutatis.radial.shakeLevel"
        static let shakeModifier = "mutatis.radial.shakeModifier"
        static let hotKeyEnabled = "mutatis.radial.hotKeyEnabled"
        static let hotKeyCode = "mutatis.radial.hotKeyCode"
        static let hotKeyModifiers = "mutatis.radial.hotKeyModifiers"
        static let hotKeyDisplay = "mutatis.radial.hotKeyDisplay"
        static let resizeEdge = "mutatis.radial.resizeEdge"
        static let targetSizeKB = "mutatis.radial.targetSizeKB"
        static let compressChoice = "mutatis.radial.compressChoice"
    }

    static let resizeChoices = [1080, 1280, 1920, 2560, 3840]
    static let targetSizeChoices = [500, 1000, 2000, 5000]

    @Published var shakeEnabled: Bool {
        didSet { defaults.set(shakeEnabled, forKey: Keys.shakeEnabled) }
    }

    @Published var shakeLevel: Int {
        didSet {
            let clamped = min(max(shakeLevel, ShakeCurve.range.lowerBound), ShakeCurve.range.upperBound)
            if clamped != shakeLevel {
                shakeLevel = clamped
                return
            }
            defaults.set(shakeLevel, forKey: Keys.shakeLevel)
        }
    }

    @Published var shakeModifier: ShakeModifier {
        didSet { defaults.set(shakeModifier.rawValue, forKey: Keys.shakeModifier) }
    }

    @Published var hotKeyEnabled: Bool {
        didSet {
            defaults.set(hotKeyEnabled, forKey: Keys.hotKeyEnabled)
            if oldValue != hotKeyEnabled {
                DispatchQueue.main.async { GlobalHotKey.shared.reload() }
            }
        }
    }

    /// 可以自行录制的全局快捷键（默认 ⌥⇧空格）。
    @Published var hotKey: HotKeySpec {
        didSet {
            guard oldValue != hotKey else { return }
            defaults.set(Int(hotKey.keyCode), forKey: Keys.hotKeyCode)
            defaults.set(Int(hotKey.modifiers), forKey: Keys.hotKeyModifiers)
            defaults.set(hotKey.display, forKey: Keys.hotKeyDisplay)
            DispatchQueue.main.async { GlobalHotKey.shared.reload() }
        }
    }

    /// 「编辑 → 缩到 …px」的长边上限
    @Published var resizeEdge: Int {
        didSet { defaults.set(resizeEdge, forKey: Keys.resizeEdge) }
    }
    /// 「编辑 → 压到 …内」的目标大小（KB）
    @Published var targetSizeKB: Int {
        didSet { defaults.set(targetSizeKB, forKey: Keys.targetSizeKB) }
    }
    /// 「编辑 → 压缩图片」用的质量档位
    @Published var compressChoice: CompressChoice {
        didSet { defaults.set(compressChoice.rawValue, forKey: Keys.compressChoice) }
    }

    /// 全局快捷键注册失败时的说明。
    @Published var hotKeyError: String?

    private init() {
        shakeEnabled = defaults.object(forKey: Keys.shakeEnabled) as? Bool ?? true
        let storedLevel = defaults.integer(forKey: Keys.shakeLevel)
        shakeLevel = storedLevel == 0 ? ShakeCurve.default : min(max(storedLevel, 1), 10)
        shakeModifier = defaults.string(forKey: Keys.shakeModifier)
            .flatMap(ShakeModifier.init(rawValue:)) ?? .none
        hotKeyEnabled = defaults.object(forKey: Keys.hotKeyEnabled) as? Bool ?? true
        if let display = defaults.string(forKey: Keys.hotKeyDisplay),
           let _ = defaults.object(forKey: Keys.hotKeyModifiers) {
            let code = UInt32(defaults.integer(forKey: Keys.hotKeyCode))
            let modifiers = UInt32(defaults.integer(forKey: Keys.hotKeyModifiers))
            if modifiers != 0, !display.isEmpty {
                hotKey = HotKeySpec(keyCode: code, modifiers: modifiers, display: display)
            } else {
                hotKey = .default
            }
        } else {
            hotKey = .default
        }
        let edge = defaults.integer(forKey: Keys.resizeEdge)
        resizeEdge = Self.resizeChoices.contains(edge) ? edge : 1920
        let target = defaults.integer(forKey: Keys.targetSizeKB)
        targetSizeKB = Self.targetSizeChoices.contains(target) ? target : 1000
        compressChoice = defaults.string(forKey: Keys.compressChoice)
            .flatMap(CompressChoice.init(rawValue:)) ?? .balanced
    }

    /// 把主窗口的选项（质量 / DPI / OCR / 输出位置）和圆环自己的编辑参数合成一份偏好。
    func preferences() -> RadialPreferences {
        var preferences = RadialPreferences()
        let defaults = UserDefaults.standard
        if defaults.object(forKey: "mutatis.quality") != nil {
            let raw = defaults.double(forKey: "mutatis.quality")
            preferences.imageQuality = raw > 1 ? min(max(raw / 100, 0.05), 1) : min(max(raw, 0.05), 1)
        }
        if defaults.object(forKey: "mutatis.dpi") != nil {
            let dpi = defaults.integer(forKey: "mutatis.dpi")
            if dpi > 0 { preferences.pdfDPI = dpi }
        }
        if let languages = defaults.stringArray(forKey: "mutatis.ocrLanguages"), !languages.isEmpty {
            preferences.ocrLanguages = languages
        }
        if defaults.object(forKey: "mutatis.maxEdge") != nil {
            let edge = defaults.integer(forKey: "mutatis.maxEdge")
            preferences.maxEdge = edge > 0 ? edge : nil
        }
        if defaults.string(forKey: "mutatis.outputMode") == OutputMode.fixedFolder.rawValue,
           let path = defaults.string(forKey: "mutatis.outputDirectory"), !path.isEmpty {
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory), isDirectory.boolValue {
                preferences.outputDirectory = URL(fileURLWithPath: path, isDirectory: true)
            }
        }
        preferences.resizeEdge = resizeEdge
        preferences.targetSizeKB = targetSizeKB
        preferences.compressQuality = compressChoice.quality
        return preferences
    }
}
