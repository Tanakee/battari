import SwiftUI

/// 色。ノートPCに貼るステッカーのような、はっきりした原色を使う。紫・グラデーション・色付きの影は使わない
enum Theme {
    static let ink = Color(hex: 0x151515)
    static let sub = Color(hex: 0x6D6A64)
    static let label = Color(hex: 0x3E3B36)
    /// 机の天板のような、少し温かみのある明るいグレー
    static let background = Color(hex: 0xF1EEE8)
    /// リンク・入力欄のフォーカスなど
    static let accent = Color(hex: 0x1F5BFF)
    /// ロゴのステッカーと主ボタン
    static let logoRed = Color(hex: 0xFF4A1C)
    static let red = Color(hex: 0xE0301E)
    static let green = Color(hex: 0x18A957)
    static let fieldBorder = Color(hex: 0xDAD5CB)
    static let gray = Color(hex: 0xE6E2DA)
    static let placeholder = Color(hex: 0xA8A398)
    /// G5・G6（交換中）の背景
    static let dark = Color(hex: 0x151515)
}

/// 書体。本文は M PLUS 1p、ロゴと枚数の数字は Dela Gothic One。
/// Dela Gothic One は極太で、画数の多い漢字や小さい文字はつぶれるので、ロゴと数字にだけ使う
extension Font {
    /// 本文。M PLUS 1p は約物を詰める機能（palt）を持たないので、句読点は全角幅のまま組む
    static func app(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .custom(AppFont.body(weight), fixedSize: size)
    }

    static func display(_ size: CGFloat) -> Font {
        .custom(AppFont.display, fixedSize: size)
    }
}

enum AppFont {
    static let display = "DelaGothicOne-Regular"

    /// 同梱している太さ（Medium・Bold・ExtraBold）のどれかに寄せる
    static func body(_ weight: Font.Weight) -> String {
        switch weight {
        case .heavy, .black: return "MPLUS1p-ExtraBold"
        case .bold, .semibold: return "MPLUS1p-Bold"
        default: return "MPLUS1p-Medium"
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

/// 画面下部の大きいボタン。主ボタンはロゴと同じ赤
struct PillButtonStyle: ButtonStyle {
    enum Kind { case primary, ghost, gray, danger }
    var kind: Kind = .primary
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        configuration.label
            .font(.app(17, .heavy))
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .foregroundStyle(foreground)
            .background(background, in: shape)
            .overlay(shape.strokeBorder(border, lineWidth: 1.5))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.45)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }

    private var foreground: Color {
        switch kind {
        case .primary: return .white
        case .ghost: return Theme.ink
        case .gray: return Theme.label
        case .danger: return Theme.red
        }
    }

    private var background: Color {
        switch kind {
        case .primary: return Theme.logoRed
        case .gray: return Theme.gray
        case .ghost, .danger: return .white
        }
    }

    private var border: Color {
        switch kind {
        case .ghost: return Theme.ink
        case .danger: return Theme.red.opacity(0.35)
        case .primary, .gray: return .clear
        }
    }
}

/// ロゴ。それ自体を型抜きステッカーにして、少し傾けて貼る
struct Logo: View {
    var size: CGFloat = 26

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.42, style: .continuous)
        Text("BATTARI")
            .font(.display(size))
            .kerning(size * 0.04)
            .foregroundStyle(.white)
            .padding(.horizontal, size * 0.55)
            .padding(.top, size * 0.16)
            .padding(.bottom, size * 0.26)
            .background(Theme.logoRed, in: shape)
            .overlay(shape.strokeBorder(.white, lineWidth: max(3, size * 0.15)))
            .compositingGroup()
            .shadow(color: .black.opacity(0.32), radius: 0.6, y: 0.7)
            .shadow(color: .black.opacity(0.10), radius: 2.5, y: 1.5)
            .rotationEffect(.degrees(-4))
            .accessibilityLabel("BATTARI")
    }
}

/// 入力欄の見た目
struct FieldBackground: ViewModifier {
    var focused: Bool
    var error: Bool = false
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14)
                .strokeBorder(error ? Theme.red : (focused ? Theme.accent : Theme.fieldBorder), lineWidth: 1.5))
    }
}

extension View {
    func fieldStyle(focused: Bool, error: Bool = false) -> some View {
        modifier(FieldBackground(focused: focused, error: error))
    }
}

struct FieldLabel: View {
    let text: String
    var required = false
    var body: some View {
        HStack(spacing: 2) {
            Text(text)
            if required { Text("*").foregroundStyle(Theme.red) }
        }
        .font(.app(13, .bold))
        .foregroundStyle(Theme.label)
    }
}

struct ErrorText: View {
    let text: String?
    var body: some View {
        if let text {
            Text(text)
                .font(.app(13, .semibold))
                .foregroundStyle(Theme.red)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
