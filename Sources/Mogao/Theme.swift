import SwiftUI
import AppKit

// MARK: - 应用外观（整体明暗风格）

/// rawValue 兼容旧的 appearance 设置（0/1/2 沿用原义，新增 3/4/5）
enum AppTheme: Int, CaseIterable, Identifiable {
    case system = 0     // 跟随系统
    case light = 1      // 浅色
    case dark = 2       // 深色
    case sepia = 3      // 暖纸
    case ink = 4        // 墨黑（OLED 纯黑）
    case dusk = 5       // 暮蓝（深蓝灰）

    var id: Int { rawValue }

    var name: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        case .sepia: return "暖纸"
        case .ink: return "墨黑"
        case .dusk: return "暮蓝"
        }
    }

    var icon: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon"
        case .sepia: return "leaf"
        case .ink: return "circle.fill"
        case .dusk: return "moon.stars"
        }
    }

    /// 对应的系统外观：浅色系用 aqua，深色系用 darkAqua，跟随系统用 nil
    var appearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light, .sepia: return NSAppearance(named: .aqua)
        case .dark, .ink, .dusk: return NSAppearance(named: .darkAqua)
        }
    }

    /// 界面底色（nil 表示用系统窗口色，自动适配明暗）
    var surfaceColor: Color? {
        switch self {
        case .system, .light, .dark: return nil
        case .sepia: return Color(red: 0.96, green: 0.93, blue: 0.85)
        case .ink: return Color.black
        case .dusk: return Color(red: 0.11, green: 0.13, blue: 0.18)
        }
    }

    /// 强调色（nil 表示用系统默认）
    var accent: Color? {
        switch self {
        case .system, .light, .dark: return nil
        case .sepia: return Color(red: 0.62, green: 0.40, blue: 0.20)
        case .ink: return Color(red: 0.85, green: 0.85, blue: 0.88)
        case .dusk: return Color(red: 0.55, green: 0.66, blue: 0.95)
        }
    }

    /// 设置面板里的主题预览渐变
    var swatches: [Color] {
        switch self {
        case .system: return [Color(white: 0.85), Color(white: 0.25)]
        case .light: return [.white, Color(white: 0.88)]
        case .dark: return [Color(white: 0.30), Color(white: 0.12)]
        case .sepia: return [Color(red: 0.96, green: 0.91, blue: 0.78), Color(red: 0.85, green: 0.74, blue: 0.55)]
        case .ink: return [Color(white: 0.18), .black]
        case .dusk: return [Color(red: 0.20, green: 0.26, blue: 0.42), Color(red: 0.08, green: 0.10, blue: 0.20)]
        }
    }

    /// 应用到 AppKit（系统外观）
    static func apply(_ theme: AppTheme) {
        DispatchQueue.main.async {
            NSApp.appearance = theme.appearance
        }
    }
}

// MARK: - 稿纸背景（写作区底色）

enum PaperTheme: Int, CaseIterable, Identifiable {
    case white = 0   // 纯白
    case cream = 1   // 米黄
    case green = 2   // 护眼绿

    var id: Int { rawValue }

    var name: String {
        switch self {
        case .white: return "纯白"
        case .cream: return "米黄"
        case .green: return "护眼绿"
        }
    }

    /// 稿纸颜色（深色外观下自动改用深底，保证可读）
    func color(isDark: Bool) -> Color {
        switch self {
        case .white:
            return isDark ? Color(red: 0.13, green: 0.13, blue: 0.14) : .white
        case .cream:
            return isDark ? Color(red: 0.20, green: 0.18, blue: 0.14) : Color(red: 0.98, green: 0.95, blue: 0.87)
        case .green:
            return isDark ? Color(red: 0.14, green: 0.19, blue: 0.16) : Color(red: 0.90, green: 0.95, blue: 0.90)
        }
    }
}

// MARK: - 视图主题修饰

struct ThemeSurface: ViewModifier {
    @AppStorage("appearance") private var appearance = 0

    func body(content: Content) -> some View {
        let theme = AppTheme(rawValue: appearance) ?? .system
        Group {
            if let surface = theme.surfaceColor {
                content.background(surface)
            } else {
                content
            }
        }
        .modifier(AccentModifier(color: theme.accent))
    }
}

private struct AccentModifier: ViewModifier {
    let color: Color?
    func body(content: Content) -> some View {
        if let color {
            content.accentColor(color)
        } else {
            content
        }
    }
}

extension View {
    func themeSurface() -> some View { modifier(ThemeSurface()) }
}

/// 根据当前外观判断是否处于深色系
func isDarkAppearance(_ raw: Int) -> Bool {
    switch AppTheme(rawValue: raw) ?? .system {
    case .dark, .ink, .dusk: return true
    case .system: return NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    default: return false
    }
}
