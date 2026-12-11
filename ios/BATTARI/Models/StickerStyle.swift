import CoreGraphics
import Foundation

/// ステッカーの形。渡す人がプロフィール（G3）で選び、交換のときに相手へ送る。
/// 送受信と保存は rawValue の文字列で行うので、あとから形を足しても古いアプリが受け取りに失敗しない
enum StickerShape: String, CaseIterable, Identifiable {
    case circle, rounded, capsule

    var id: String { rawValue }

    var name: String {
        switch self {
        case .circle: return "丸"
        case .rounded: return "角丸"
        case .capsule: return "横長"
        }
    }

    /// 幅 / 高さ
    var aspect: Double {
        switch self {
        case .circle, .rounded: return 1
        case .capsule: return 1.5
        }
    }

    /// 角丸の半径の、短い辺に対する割合。丸は短い辺の半分（=円）、横長も短い辺の半分（=両端が半円）
    var cornerRatio: Double {
        switch self {
        case .circle, .capsule: return 0.5
        case .rounded: return 0.28
        }
    }

    /// 同じ面積の正方形の一辺が side のときの幅と高さ。形が違っても見た目の大きさがそろう
    func dimensions(side: Double) -> CGSize {
        let r = aspect.squareRoot()
        return CGSize(width: side * r, height: side / r)
    }

    /// 文字列から戻す。形を持っていない（形を選べるようになる前の）データは、以前と同じくUIDから決める
    init(raw: String?, fallbackKey: String) {
        if let raw, let shape = StickerShape(rawValue: raw) {
            self = shape
        } else {
            self = Palette.stableHash(fallbackKey) % 3 == 1 ? .rounded : .circle
        }
    }
}

/// ステッカーの大きさ。渡す人が選ぶ
enum StickerSize: String, CaseIterable, Identifiable {
    case small, medium, large

    var id: String { rawValue }

    var name: String {
        switch self {
        case .small: return "小"
        case .medium: return "中"
        case .large: return "大"
        }
    }

    /// 中を1とした倍率
    var scale: Double {
        switch self {
        case .small: return 0.8
        case .medium: return 1
        case .large: return 1.3
        }
    }

    init(raw: String?) {
        self = raw.flatMap(StickerSize.init(rawValue:)) ?? .medium
    }
}

/// 天板の上でステッカーが占める大きさ（天板の幅を1とする）
struct StickerFootprint: Equatable {
    /// 回転前の幅と高さ
    var width: Double
    var height: Double
    /// 角丸の半径
    var corner: Double

    init(shape: StickerShape, size: StickerSize) {
        let d = shape.dimensions(side: StickerLayout.stickerSize * size.scale)
        width = d.width
        height = d.height
        corner = min(d.width, d.height) * shape.cornerRatio
    }

    static let standard = StickerFootprint(shape: .circle, size: .medium)

    /// ほかのステッカーとの距離をはかるときの半径
    var radius: Double { (width + height) / 4 }

    /// rotation 度回したとき、中心からいちばん遠い左右（上下）のふちまでの距離（幅基準）。
    /// 角の丸みまで含めて正確に計算するので、傾けていても天板のふちにぴったり付けられる
    func halfWidth(rotation: Double) -> Double { extent(along: width, across: height, rotation) }
    func halfHeight(rotation: Double) -> Double { extent(along: height, across: width, rotation) }

    /// 角丸長方形は「角の丸みを除いた内側の長方形」を回したものに、丸みの半径を足した形になる
    private func extent(along a: Double, across b: Double, _ rotation: Double) -> Double {
        let t = rotation * .pi / 180
        return (a / 2 - corner) * abs(cos(t)) + (b / 2 - corner) * abs(sin(t)) + corner
    }
}

extension Sticker {
    var shape: StickerShape { StickerShape(raw: shapeRaw, fallbackKey: partnerUid) }
    var size: StickerSize { StickerSize(raw: sizeRaw) }
    var footprint: StickerFootprint { StickerFootprint(shape: shape, size: size) }
}

extension MyProfile {
    var shape: StickerShape { StickerShape(raw: shapeRaw, fallbackKey: uid) }
    var size: StickerSize { StickerSize(raw: sizeRaw) }
}
