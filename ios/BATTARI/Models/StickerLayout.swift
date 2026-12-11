import Foundation

/// ステッカーを貼る位置の計算（天板上の相対座標 0.0〜1.0）
enum StickerLayout {
    /// 天板の縦横比（幅 / 高さ）。MacBook Air 13インチの天板（約30.4×21.5cm）に合わせる
    static let lidAspect = 1.41
    /// 大きさ「中」のステッカーの一辺（天板の幅に対する割合）。幅30cmの天板に5cmほどのシールを貼った大きさ
    static let stickerSize = 0.17
    /// 交換したステッカーを貼るときに、自動で付ける角度の上限（度）。自分でひねればどの角度にもできる
    static let maxRotation = 15.0
    /// この角度より小さければ、まっすぐ（0度）に吸い付かせる
    static let snapAngle = 4.0
    /// ステッカーの中心が動ける範囲。ステッカーのふちが天板のふちにぴったり付くところまで寄せられる。
    /// 角度が決まっていないとき（これから貼る位置を探すとき）は、最大の角度でもはみ出さないようにする
    static func range(for f: StickerFootprint, rotation: Double = maxRotation) -> (x: ClosedRange<Double>, y: ClosedRange<Double>) {
        let hx = min(f.halfWidth(rotation: rotation), 0.5)
        let hy = min(f.halfHeight(rotation: rotation) * lidAspect, 0.5)
        return (hx...(1 - hx), hy...(1 - hy))
    }

    static func clamp(x: Double, y: Double, footprint: StickerFootprint = .standard,
                      rotation: Double = maxRotation) -> (x: Double, y: Double) {
        let r = range(for: footprint, rotation: rotation)
        return (min(max(x, r.x.lowerBound), r.x.upperBound), min(max(y, r.y.lowerBound), r.y.upperBound))
    }

    /// 既存のステッカーとのすき間が最も大きい位置を返す（同じなら上・左を優先）
    static func freePosition(existing: [(x: Double, y: Double, footprint: StickerFootprint)],
                             for new: StickerFootprint = .standard, steps: Int = 9) -> (x: Double, y: Double) {
        if existing.isEmpty { return (0.5, 0.5) }
        let r = range(for: new)
        var best = (x: 0.5, y: 0.5)
        var bestGap = -Double.infinity
        for j in 0..<steps {
            for i in 0..<steps {
                let x = r.x.lowerBound + (r.x.upperBound - r.x.lowerBound) * Double(i) / Double(steps - 1)
                let y = r.y.lowerBound + (r.y.upperBound - r.y.lowerBound) * Double(j) / Double(steps - 1)
                // 縦方向は天板の高さで割っているので、距離を測る前に幅基準へそろえる
                let gap = existing.map { hypot($0.x - x, ($0.y - y) / lidAspect) - $0.footprint.radius - new.radius }.min()!
                if gap > bestGap + 1e-9 {
                    bestGap = gap
                    best = (x, y)
                }
            }
        }
        return best
    }

    /// -180〜180度に収め、0度の近くはまっすぐにそろえる
    static func normalizedRotation(_ degrees: Double) -> Double {
        var r = degrees.truncatingRemainder(dividingBy: 360)
        if r > 180 { r -= 360 }
        if r <= -180 { r += 360 }
        return abs(r) < snapAngle ? 0 : r
    }

    static func randomRotation<G: RandomNumberGenerator>(using rng: inout G) -> Double {
        Double.random(in: -maxRotation...maxRotation, using: &rng)
    }
}
