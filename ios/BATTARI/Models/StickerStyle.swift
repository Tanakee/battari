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

    /// 回転させると外枠が変わるか（丸は変わらない）
    var turnsWithRotation: Bool { self != .circle }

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
    var turnsWithRotation: Bool

    init(shape: StickerShape, size: StickerSize) {
        let d = shape.dimensions(side: StickerLayout.stickerSize * size.scale)
        width = d.width
        height = d.height
        turnsWithRotation = shape.turnsWithRotation
    }

    static let standard = StickerFootprint(shape: .circle, size: .medium)

    /// ほかのステッカーとの距離をはかるときの半径
    var radius: Double { (width + height) / 4 }

    /// rotation 度回したときの外枠の半分（幅基準）
    func halfWidth(rotation: Double) -> Double { rotatedExtent(width, height, rotation) / 2 }
    func halfHeight(rotation: Double) -> Double { rotatedExtent(height, width, rotation) / 2 }

    private func rotatedExtent(_ a: Double, _ b: Double, _ rotation: Double) -> Double {
        guard turnsWithRotation else { return a }
        let t = abs(rotation) * .pi / 180
        return a * cos(t) + b * sin(t)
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
