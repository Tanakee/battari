import SwiftUI
import UIKit

/// 長押しで持ち上げたステッカーを、天板と台紙のどちらへでも運べるようにする（G4）。
/// 持ち上げたステッカーは元の場所から消え、ホーム画面の一番上に重ねて指に追従させる。
/// 2本指でひねると、持ち上げているステッカー（なければ指の下にある天板のステッカー）が回る
@MainActor @Observable
final class StickerDrag {
    /// ステッカーの位置をはかる座標系（ホーム画面全体）
    static let space = "stickerDrag"

    enum Source { case lid, sheet }

    struct Lifted {
        let sticker: Sticker
        let source: Source
        /// ステッカーの中心（ホーム画面の座標）
        var center: CGPoint
        /// 持ち上げたときの指と中心のずれ
        var grab: CGSize
    }

    /// ひねっている最中のステッカーと、ひねり始めからの角度（度）
    struct Twist {
        let sticker: Sticker
        let start: Double
        var delta: Double

        /// 今の角度。まっすぐ（0度）の近くでは吸い付かせる
        var angle: Double { StickerLayout.normalizedRotation(start + delta) }
    }

    private(set) var lifted: Lifted?
    private(set) var twist: Twist?
    /// 天板・台紙の位置（ホーム画面の座標）。落とした先を決めるのに使う
    var lidFrame: CGRect = .zero
    var sheetFrame: CGRect = .zero

    /// 指を離したときに呼ぶ。落とした先の判定と保存は呼び出し側で行う
    var onDrop: (Lifted, DropTarget) -> Void = { _, _ in }
    var onTap: (Sticker) -> Void = { _ in }
    /// ひねり終えたときに呼ぶ（角度の保存は呼び出し側で行う）
    var onTwistEnd: (Sticker, Double) -> Void = { _, _ in }
    /// ひねり始めた位置にあるステッカーを探す（天板の上のもの）
    var stickerAt: (CGPoint) -> Sticker? = { _ in nil }

    /// 持ち上げたステッカーの、中心からふちまでの距離（pt）
    private var liftedHalfSize: CGSize {
        guard let lifted else { return .zero }
        let f = lifted.sticker.footprint
        let r = rotation(of: lifted.sticker)
        return CGSize(width: f.halfWidth(rotation: r) * lidFrame.width, height: f.halfHeight(rotation: r) * lidFrame.width)
    }

    /// ステッカーが少しでも天板にかかっているか。端に寄せようとして指が行き過ぎても、天板に貼る扱いにする
    var isOverLid: Bool {
        guard let lifted else { return false }
        let half = liftedHalfSize
        return lidFrame.insetBy(dx: -half.width, dy: -half.height).contains(lifted.center)
    }

    /// 天板から持ち上げたものを、天板の下（台紙の側）まで運んだか。離すと台紙に戻る
    var isOverSheet: Bool {
        guard let lifted, lifted.source == .lid else { return false }
        return lifted.center.y > lidFrame.maxY + liftedHalfSize.height
    }

    /// 離したときに天板へ貼るか。天板から持ち上げたものは、台紙へ運んだとき以外は天板に残す（はみ出した分は端に寄せる）
    var dropsOnLid: Bool {
        guard let lifted else { return false }
        return lifted.source == .lid ? !isOverSheet : isOverLid
    }

    /// 表示する角度。ひねっている最中はその角度を見せる
    func rotation(of sticker: Sticker) -> Double {
        if let twist, twist.sticker.id == sticker.id { return twist.angle }
        return sticker.rotation
    }

    func lift(_ sticker: Sticker, from source: Source, center: CGPoint, finger: CGPoint) {
        lifted = Lifted(sticker: sticker, source: source, center: center,
                        grab: CGSize(width: center.x - finger.x, height: center.y - finger.y))
    }

    func move(finger: CGPoint) {
        guard let grab = lifted?.grab else { return }
        lifted?.center = CGPoint(x: finger.x + grab.width, y: finger.y + grab.height)
    }

    func drop() {
        guard let lifted else { return }
        let target: DropTarget = dropsOnLid ? .lid : (isOverSheet ? .sheet : .none)
        self.lifted = nil
        onDrop(lifted, target)
    }

    enum DropTarget { case lid, sheet, none }

    func cancel() {
        lifted = nil
    }

    func beginTwist(at point: CGPoint) {
        guard let sticker = lifted?.sticker ?? stickerAt(point) else { return }
        twist = Twist(sticker: sticker, start: sticker.rotation, delta: 0)
    }

    func updateTwist(degrees: Double) {
        twist?.delta = degrees
    }

    func endTwist() {
        guard let twist else { return }
        self.twist = nil
        onTwistEnd(twist.sticker, twist.angle)
    }
}

extension View {
    /// タップで詳細、長押しで持ち上げて運ぶ。天板・台紙のどちらのステッカーにも同じ操作を付ける
    func liftableSticker(_ sticker: Sticker, from source: StickerDrag.Source) -> some View {
        modifier(LiftableSticker(sticker: sticker, source: source))
    }
}

private struct LiftableSticker: ViewModifier {
    let sticker: Sticker
    let source: StickerDrag.Source
    @Environment(StickerDrag.self) private var drag

    private var isLifted: Bool { drag.lifted?.sticker.id == sticker.id }

    func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { geo in
                    let frame = geo.frame(in: .named(StickerDrag.space))
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { drag.onTap(sticker) }
                        // SwiftUI の長押し＋ドラッグは触れた瞬間からタッチを取り、台紙のスクロールを止めてしまう。
                        // UIKit の長押しは、押してすぐ指が動けば失敗してスクロールに譲る
                        .gesture(LongPressRecognizer { phase, finger in
                            switch phase {
                            case .began:
                                drag.lift(sticker, from: source, center: CGPoint(x: frame.midX, y: frame.midY), finger: finger)
                            case .changed: drag.move(finger: finger)
                            case .ended: drag.drop()
                            case .cancelled: drag.cancel()
                            }
                        })
                }
            }
            .opacity(isLifted ? 0 : 1)
            .accessibilityAction(named: "詳細を見る") { drag.onTap(sticker) }
    }
}

enum RecognizerPhase { case began, changed, ended, cancelled }

/// 長押しで持ち上げ、そのまま指で運ぶ
struct LongPressRecognizer: UIGestureRecognizerRepresentable {
    let action: (RecognizerPhase, CGPoint) -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = 0.3
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let point = context.converter.location(in: .named(StickerDrag.space))
        switch recognizer.state {
        case .began: action(.began, point)
        case .changed: action(.changed, point)
        case .ended: action(.ended, point)
        case .cancelled, .failed: action(.cancelled, point)
        default: break
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> SimultaneousDelegate { SimultaneousDelegate() }
}

/// 2本指でひねる
struct RotationRecognizer: UIGestureRecognizerRepresentable {
    let action: (RecognizerPhase, CGPoint, Double) -> Void

    func makeUIGestureRecognizer(context: Context) -> UIRotationGestureRecognizer {
        let recognizer = UIRotationGestureRecognizer()
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIRotationGestureRecognizer, context: Context) {
        let point = context.converter.location(in: .named(StickerDrag.space))
        let degrees = Double(recognizer.rotation) * 180 / .pi
        switch recognizer.state {
        case .began: action(.began, point, degrees)
        case .changed: action(.changed, point, degrees)
        case .ended: action(.ended, point, degrees)
        case .cancelled, .failed: action(.cancelled, point, degrees)
        default: break
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> SimultaneousDelegate { SimultaneousDelegate() }
}

/// 長押しで運びながら、もう1本の指でひねれるようにする
final class SimultaneousDelegate: NSObject, UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        // スクロールとは同時に動かさない（長押しが成立するまではスクロールを優先する）
        !(other is UIPanGestureRecognizer && other.view is UIScrollView)
    }
}
