import SwiftUI

/// G4 天板の下の台紙。しまってあるステッカーを、本物のシールシートのように大きさの違うものも詰めて並べる。
/// 操作は天板と同じ（タップで詳細・長押しで持ち上げて天板へ運ぶ）
struct StickerSheet: View {
    let stickers: [Sticker]
    let namespace: Namespace.ID
    /// 天板から持ち上げたステッカーが上に来ている（離すと台紙に戻る）
    var receiving = false
    @Environment(StickerDrag.self) private var drag

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("台紙")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                Text("\(stickers.count)枚")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.sub)
                Spacer()
            }
            .padding(.horizontal, 4)

            GeometryReader { geo in
                // 天板の上と同じ大きさで並べる（台紙と天板のあいだを移るときに大きさが跳ねない）
                let base = geo.size.width * StickerLayout.stickerSize
                ZStack {
                    BackingPaper()
                    ScrollView {
                        StickerPackingLayout {
                            ForEach(stickers) { sticker in
                                StickerImage(image: sticker.iconImage, shape: sticker.shape, size: base * sticker.size.scale)
                                    .matchedGeometryEffect(id: sticker.id, in: namespace)
                                    .liftableSticker(sticker, from: .sheet)
                                    .accessibilityLabel("\(sticker.displayName)さんのステッカー")
                                    .accessibilityAddTraits(.isButton)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollDisabled(drag.lifted != nil)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    // 天板からはがしたステッカーを受け止める
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Theme.accent, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        .background(Theme.accent.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .opacity(receiving ? 1 : 0)
                        .animation(.easeOut(duration: 0.15), value: receiving)
                        .allowsHitTesting(false)
                    if stickers.isEmpty {
                        Text(receiving ? "ここで離すと台紙に戻します" : "台紙のステッカーは全部貼りました\n近くの人と交換して増やそう")
                            .font(.system(size: 13, weight: .semibold))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Theme.sub)
                    }
                }
            }
        }
    }
}

/// 大きさ・形の違うステッカーを、渡された順に上から詰めて並べる。
/// 横幅を細かい区切りに分け、それぞれの区切りがどこまで埋まったか（スカイライン）を覚えておき、
/// 一番上に置ける場所（同じ高さなら左）へ置いていく
struct StickerPackingLayout: Layout {
    var spacing: CGFloat = 10
    var padding: CGFloat = 16
    /// 横方向の区切りの幅（pt）。小さいほどすき間なく詰まる
    private let unit: CGFloat = 2

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        let frames = arrange(width: width, subviews: subviews)
        return CGSize(width: width, height: (frames.map(\.maxY).max() ?? 0) + padding)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (frame, subview) in zip(arrange(width: bounds.width, subviews: subviews), subviews) {
            subview.place(at: CGPoint(x: bounds.minX + frame.midX, y: bounds.minY + frame.midY),
                          anchor: .center, proposal: ProposedViewSize(frame.size))
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [CGRect] {
        // 右端のステッカーの後ろには間隔がいらないので、その分を足して区切る
        let slots = max(1, Int((width - padding * 2 + spacing) / unit))
        var skyline = [CGFloat](repeating: padding, count: slots)
        return subviews.map { subview in
            let size = subview.sizeThatFits(.unspecified)
            let span = min(slots, Int(((size.width + spacing) / unit).rounded(.up)))
            var best = (slot: 0, y: CGFloat.infinity)
            for slot in 0...(slots - span) {
                let y = skyline[slot..<(slot + span)].max()!
                if y < best.y - 0.5 { best = (slot, y) }
            }
            for i in best.slot..<(best.slot + span) { skyline[i] = best.y + size.height + spacing }
            return CGRect(x: padding + CGFloat(best.slot) * unit, y: best.y, width: size.width, height: size.height)
        }
    }
}

/// シールの台紙（はく離紙）。白くつやのある紙に、端へ小さく印刷を入れる
private struct BackingPaper: View {
    var body: some View {
        let paper = RoundedRectangle(cornerRadius: 18, style: .continuous)
        paper
            .fill(LinearGradient(colors: [.white, Color(hex: 0xF3F4F8)], startPoint: .top, endPoint: .bottom))
            .overlay(paper.strokeBorder(Color.black.opacity(0.06), lineWidth: 0.8))
            .overlay(alignment: .bottomTrailing) {
                Text("BATTARI STICKERS")
                    .font(.system(size: 8, weight: .heavy, design: .rounded))
                    .kerning(1.5)
                    .foregroundStyle(Theme.sub.opacity(0.35))
                    .padding(10)
            }
            .shadow(color: Color(hex: 0x1E1E3C).opacity(0.06), radius: 1, y: 1)
            .shadow(color: Color(hex: 0x1E1E3C).opacity(0.08), radius: 10, y: 6)
    }
}
