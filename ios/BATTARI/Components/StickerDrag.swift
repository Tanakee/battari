import SwiftUI

/// 長押しで持ち上げたステッカーを、天板と台紙のどちらへでも運べるようにする（G4）。
/// 持ち上げたステッカーは元の場所から消え、ホーム画面の一番上に重ねて指に追従させる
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
    }

    private(set) var lifted: Lifted?
    /// 天板・台紙の位置（ホーム画面の座標）。落とした先を決めるのに使う
    var lidFrame: CGRect = .zero
    var sheetFrame: CGRect = .zero

    /// 指を離したときに呼ぶ。落とした先の判定と保存は呼び出し側で行う
    var onDrop: (Lifted) -> Void = { _ in }
    var onTap: (Sticker) -> Void = { _ in }

    /// 天板の上にあるか（少しはみ出していても天板に貼る扱いにする）
    var isOverLid: Bool {
        guard let lifted else { return false }
        return lidFrame.insetBy(dx: -16, dy: -16).contains(lifted.center)
    }

    /// 天板から持ち上げたものを、台紙の上まで運んだか
    var isOverSheet: Bool {
        guard let lifted, lifted.source == .lid else { return false }
        return !isOverLid && (sheetFrame.contains(lifted.center) || lifted.center.y > lidFrame.maxY)
    }

    func lift(_ sticker: Sticker, from source: Source, center: CGPoint) {
        lifted = Lifted(sticker: sticker, source: source, center: center)
    }

    func move(to center: CGPoint) {
        lifted?.center = center
    }

    func drop() {
        guard let lifted else { return }
        self.lifted = nil
        onDrop(lifted)
    }

    func cancel() {
        lifted = nil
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
    /// 長押しが成立してから指を離すまで true。途中で取り消されたときも自動で false に戻る
    @GestureState private var holding = false

    private var isLifted: Bool { drag.lifted?.sticker.id == sticker.id }

    func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { geo in
                    let frame = geo.frame(in: .named(StickerDrag.space))
                    let center = CGPoint(x: frame.midX, y: frame.midY)
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { drag.onTap(sticker) }
                        .gesture(liftGesture(from: center))
                }
            }
            .opacity(isLifted ? 0 : 1)
            .onChange(of: holding) { _, now in
                // 指を離したときは onEnded が先に落とし先を決める。そうならずに終わった（取り消された）ときだけ元に戻す
                guard !now else { return }
                DispatchQueue.main.async {
                    if drag.lifted?.sticker.id == sticker.id { drag.cancel() }
                }
            }
            .accessibilityAction(named: "詳細を見る") { drag.onTap(sticker) }
    }

    private func liftGesture(from center: CGPoint) -> some Gesture {
        // 持ち上げた直後から指に追従させるため、DragGesture の最小移動量は 0 にする
        LongPressGesture(minimumDuration: 0.3)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named(StickerDrag.space)))
            .updating($holding) { value, state, _ in
                if case .second(true, _) = value { state = true }
            }
            .onChanged { value in
                guard case let .second(true, d) = value else { return }
                if !isLifted { drag.lift(sticker, from: source, center: center) }
                if let d {
                    drag.move(to: CGPoint(x: center.x + d.translation.width, y: center.y + d.translation.height))
                }
            }
            .onEnded { value in
                guard case .second(true, _) = value else { return }
                drag.drop()
            }
    }
}
