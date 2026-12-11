import SwiftUI

/// 型抜きしたビニールシール風のステッカー
struct StickerImage: View {
    let image: Data
    var shape: StickerShape = .circle
    /// 同じ面積の正方形の一辺。横長の形も、丸と同じくらいの大きさに見える
    var size: CGFloat
    /// 白い縁（型抜きシールのふち）を付けるか。なしでも外形の大きさは変えない
    var border = true
    var lifted = false

    private var dimensions: CGSize { shape.dimensions(side: size) }

    private func shape(inset: CGFloat = 0) -> AnyShape {
        let short = min(dimensions.width, dimensions.height)
        switch shape {
        case .circle: return AnyShape(Circle())
        case .rounded:
            return AnyShape(RoundedRectangle(cornerRadius: max(0, short * shape.cornerRatio - inset), style: .continuous))
        case .capsule: return AnyShape(Capsule(style: .continuous))
        }
    }

    var body: some View {
        // 型抜きシールの白いふち。本物のシールと同じく、絵柄に対して太めにとる
        let d = dimensions
        let border = self.border ? max(2, min(d.width, d.height) * 0.065) : 0
        ZStack {
            shape().fill(Color.white)
            Group {
                if let ui = UIImage(data: image) {
                    Image(uiImage: ui).resizable().scaledToFill()
                } else {
                    Theme.gray
                }
            }
            .frame(width: d.width - border * 2, height: d.height - border * 2)
            .clipShape(shape(inset: border))
            // 印刷面と白ふちの境目をわずかに沈ませる
            .overlay(shape(inset: border).stroke(Color.black.opacity(0.08), lineWidth: 0.5))
            // ラミネートのツヤ：左上から光が当たり、右下はわずかに暗い
            shape().fill(LinearGradient(stops: [
                .init(color: .white.opacity(0.42), location: 0),
                .init(color: .white.opacity(0.10), location: 0.32),
                .init(color: .clear, location: 0.48),
                .init(color: .black.opacity(0.07), location: 1),
            ], startPoint: .topLeading, endPoint: .bottomTrailing))
            .allowsHitTesting(false)
            // 型抜きの断面
            // AnyShape は strokeBorder を持たないので、倍の太さで描いて内側だけ残す
            shape().stroke(Color.black.opacity(0.12), lineWidth: 1.2).clipShape(shape())
        }
        .frame(width: d.width, height: d.height)
        .compositingGroup()
        // 持ち上げ・置くときは影と大きさだけ動かす。画像まで含めてアニメーションさせると、
        // 描き直した画像がクロスフェードして一瞬半透明に見える
        .animation(.spring(duration: 0.22)) { content in
            content
                // 貼ってあるときは天板に密着した鋭い影＋ごく薄い回り込み、持ち上げると影が離れて広がる
                .shadow(color: .black.opacity(lifted ? 0.16 : 0.34), radius: lifted ? 3 : 0.6, y: lifted ? 4 : 0.7)
                .shadow(color: .black.opacity(lifted ? 0.26 : 0.10), radius: lifted ? 14 : 2.5, y: lifted ? 12 : 1.5)
                // はがしかけのように少しだけ反る
                .rotation3DEffect(.degrees(lifted ? 9 : 0), axis: (x: 1, y: -0.7, z: 0), perspective: 0.55)
                .scaleEffect(lifted ? 1.08 : 1)
        }
    }
}

/// 天板の色（アルマイト仕上げ）
enum LidFinish: String, CaseIterable, Identifiable {
    case silver, spaceGray, midnight, sky, blush

    var id: String { rawValue }

    var name: String {
        switch self {
        case .silver: return "シルバー"
        case .spaceGray: return "スペースグレイ"
        case .midnight: return "ミッドナイト"
        case .sky: return "スカイ"
        case .blush: return "ブラッシュ"
        }
    }

    /// 左上（光が当たる側）→ 右下
    var colors: [Color] {
        switch self {
        case .silver: return [Color(hex: 0xE6E8EC), Color(hex: 0xD3D6DC), Color(hex: 0xC2C6CE)]
        case .spaceGray: return [Color(hex: 0x8D9098), Color(hex: 0x74777F), Color(hex: 0x62656D)]
        case .midnight: return [Color(hex: 0x3B4356), Color(hex: 0x2C3343), Color(hex: 0x222836)]
        case .sky: return [Color(hex: 0xDCE7F3), Color(hex: 0xC6D6E8), Color(hex: 0xB3C6DC)]
        case .blush: return [Color(hex: 0xF3E1DE), Color(hex: 0xE6CCC8), Color(hex: 0xD8BAB6)]
        }
    }

    var isDark: Bool { self == .spaceGray || self == .midnight }
}

/// ブラスト仕上げのアルミの細かい粒子。一度だけ描いて敷き詰める
private enum GrainTexture {
    static let image: UIImage = {
        let side: CGFloat = 160
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        var rng = SystemRandomNumberGenerator()
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { ctx in
            let g = ctx.cgContext
            let dot = 1.0 / 3
            for _ in 0..<26_000 {
                let light = Bool.random(using: &rng)
                g.setFillColor(UIColor(white: light ? 1 : 0, alpha: .random(in: 0.03..<0.09, using: &rng)).cgColor)
                g.fill(CGRect(x: .random(in: 0..<side, using: &rng), y: .random(in: 0..<side, using: &rng),
                              width: dot, height: dot))
            }
        }
    }()
}

/// 仮想ノートパソコンの天板
struct LaptopLid<Content: View>: View {
    @AppStorage("lidFinish") private var finishRaw = LidFinish.silver.rawValue
    @ViewBuilder var content: (CGSize) -> Content

    private var finish: LidFinish { LidFinish(rawValue: finishRaw) ?? .silver }

    var body: some View {
        let radius: CGFloat = 16
        let lid = RoundedRectangle(cornerRadius: radius, style: .continuous)
        GeometryReader { geo in
            ZStack {
                ZStack {
                    // 地の色
                    lid.fill(LinearGradient(colors: finish.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    // ブラスト仕上げの粒子
                    Image(uiImage: GrainTexture.image)
                        .resizable(resizingMode: .tile)
                        .clipShape(lid)
                    // 斜めに差し込む映り込み
                    lid.fill(LinearGradient(stops: [
                        .init(color: .white.opacity(0), location: 0.18),
                        .init(color: .white.opacity(finish.isDark ? 0.10 : 0.22), location: 0.34),
                        .init(color: .white.opacity(0), location: 0.52),
                    ], startPoint: .topLeading, endPoint: .bottomTrailing))
                    // ふちの面取り：光の当たる左上は明るく、右下は暗く
                    lid.strokeBorder(LinearGradient(colors: [.white.opacity(finish.isDark ? 0.35 : 0.9),
                                                             .white.opacity(0.15),
                                                             .black.opacity(0.18)],
                                                    startPoint: .topLeading, endPoint: .bottomTrailing),
                                     lineWidth: 2.5)
                    lid.strokeBorder(Color.black.opacity(finish.isDark ? 0.45 : 0.14), lineWidth: 0.6)
                }
                // 影は土台だけに落とす（ステッカーには付けない）
                .compositingGroup()
                .shadow(color: Color.black.opacity(0.10), radius: 2, y: 2)
                .shadow(color: Color.black.opacity(0.16), radius: 18, y: 16)
                LidEmblem(finish: finish)
                    .frame(width: geo.size.width * 0.09, height: geo.size.width * 0.09)
                content(geo.size)
            }
        }
        .aspectRatio(StickerLayout.lidAspect, contentMode: .fit)
    }
}

/// 天板中央のロゴ（鏡面仕上げ）
private struct LidEmblem: View {
    let finish: LidFinish

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width
            Text("B")
                .font(.display(s * 0.78))
                .frame(width: s, height: s)
                .foregroundStyle(LinearGradient(colors: finish.isDark
                                                    ? [Color(hex: 0x9CA3B4), Color(hex: 0x4A5062), Color(hex: 0x8A91A2)]
                                                    : [.white, Color(hex: 0xA9AEB8), Color(hex: 0xF4F5F7)],
                                                startPoint: .topLeading, endPoint: .bottomTrailing))
                // 天板に少し沈めて刻印に見せる
                .shadow(color: .black.opacity(finish.isDark ? 0.5 : 0.18), radius: 0.5, x: -0.5, y: -0.5)
                .shadow(color: .white.opacity(finish.isDark ? 0.15 : 0.7), radius: 0.5, x: 0.5, y: 0.8)
        }
        .accessibilityHidden(true)
    }
}

/// 天板の上にステッカーを並べる（G4）。操作（タップで詳細・長押しで持ち上げる）は liftableSticker が受け持つ
struct StickerCanvas: View {
    let stickers: [Sticker]
    var size: CGSize
    /// 台紙とのあいだで移る動きに使う（G4のみ）
    var namespace: Namespace.ID?
    /// G4 では持ち上げて動かせる。false なら見せるだけ
    var interactive = true
    @Environment(StickerDrag.self) private var drag: StickerDrag?

    var body: some View {
        ForEach(stickers.sorted { $0.zIndex < $1.zIndex }) { sticker in
            // ひねっている最中は、その角度で見せる（回してはみ出す分は内側へ寄せる）
            let rotation = drag?.rotation(of: sticker) ?? sticker.rotation
            let p = StickerLayout.clamp(x: sticker.positionX, y: sticker.positionY,
                                        footprint: sticker.footprint, rotation: rotation)
            StickerImage(image: sticker.iconImage, shape: sticker.shape,
                         size: size.width * StickerLayout.stickerSize * sticker.size.scale, border: sticker.hasBorder)
                .rotationEffect(.degrees(rotation))
                .matchedSticker(sticker.id, in: namespace)
                .modifier(LiftableIf(enabled: interactive, sticker: sticker))
                .position(x: p.x * size.width, y: p.y * size.height)
                .zIndex(Double(sticker.zIndex))
                .accessibilityLabel("\(sticker.displayName)さんのステッカー")
                .accessibilityValue("\(Int(rotation.rounded()))度")
                .accessibilityAddTraits(.isButton)
        }
    }
}

private struct LiftableIf: ViewModifier {
    let enabled: Bool
    let sticker: Sticker

    func body(content: Content) -> some View {
        if enabled {
            content.liftableSticker(sticker, from: .lid)
        } else {
            content
        }
    }
}

extension View {
    /// 台紙と天板で同じステッカーを結びつけ、移るときに飛んでいくように見せる
    @ViewBuilder
    func matchedSticker(_ id: UUID, in namespace: Namespace.ID?) -> some View {
        if let namespace {
            matchedGeometryEffect(id: id, in: namespace)
        } else {
            self
        }
    }
}
