import SwiftData
import SwiftUI

/// G4 ホーム（ステッカーコレクション）
struct HomeView: View {
    let profile: MyProfile
    @Environment(\.modelContext) private var context
    @Query(sort: \Sticker.zIndex) private var stickers: [Sticker]
    @State private var editing = false
    @State private var exchanging = false
    /// 台紙と天板のあいだでステッカーが移る動き
    @Namespace private var stickerSpace
    @State private var selected: Sticker?
    /// G8で選んだ操作。シートを閉じてから反映する（表示中のステッカーを消すと落ちるため）
    @State private var pending: (Sticker, StickerAction)?
    /// 長押しで持ち上げたステッカー（天板・台紙の共通）
    @State private var drag = StickerDrag()

    private var placed: [Sticker] { stickers.filter(\.isPlaced) }
    /// 台紙にあるステッカー（新しく交換した順）
    private var stored: [Sticker] { stickers.filter { !$0.isPlaced }.sorted { $0.exchangedAt > $1.exchangedAt } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Logo()
                Spacer()
                Button { editing = true } label: {
                    StickerImage(image: profile.iconImage, shape: profile.shape, size: 48)
                }
                .accessibilityLabel("プロフィールを編集")
            }
            .padding(.top, 12)

            HStack(alignment: .lastTextBaseline, spacing: 8) {
                Text(Format.stickerCount(stickers.count))
                    .font(.system(size: 44, weight: .black, design: .rounded))
                Text("枚のステッカー")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.sub)
            }
            .padding(.top, 8)

            LaptopLid { size in
                StickerCanvas(stickers: placed, size: size, namespace: stickerSpace)
                if placed.isEmpty {
                    Text(stickers.isEmpty ? "まだステッカーがありません\n近くの人と交換してみよう" : "台紙から\n貼りたいステッカーを選ぼう")
                        .font(.system(size: 14, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Theme.label.opacity(0.7))
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("lid")
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(StickerDrag.space)) } action: { drag.lidFrame = $0 }
            .padding(.top, 16)
            .padding(.horizontal, 4)

            if !stickers.isEmpty {
                // 天板・台紙のどちらのステッカーも同じ操作
                Text("タップで詳細・長押しで持ち上げて、天板と台紙のあいだを運べます")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.sub)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 10)
            }

            StickerSheet(stickers: stored, namespace: stickerSpace, receiving: drag.isOverSheet)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("sheet")
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(StickerDrag.space)) } action: { drag.sheetFrame = $0 }
                .padding(.top, 14)
                .padding(.bottom, 16)

            Button { exchanging = true } label: {
                Label("近くの人と交換する", systemImage: "dot.radiowaves.left.and.right")
            }
            .buttonStyle(PillButtonStyle())
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 20)
        .overlay { liftedSticker }
        .coordinateSpace(.named(StickerDrag.space))
        .environment(drag)
        .sensoryFeedback(.impact(weight: .light), trigger: drag.lifted?.sticker.id) { _, new in new != nil }
        .onAppear {
            drag.onTap = { selected = $0 }
            drag.onDrop = { drop($0) }
        }
        .background(Theme.background.ignoresSafeArea())
        .fullScreenCover(isPresented: $editing) {
            ProfileEditView(mode: .edit(profile))
        }
        .fullScreenCover(isPresented: $exchanging) {
            ExchangeFlowView(profile: profile)
        }
        #if DEBUG
        .onAppear {
            switch DemoData.screen {
            case "G3": editing = true
            case "G5", "G5r", "G6": exchanging = true
            case "G8": selected = placed.first
            default: break
            }
        }
        #endif
        .sheet(item: $selected, onDismiss: {
            if let (sticker, action) = pending {
                withAnimation(.spring(duration: 0.45, bounce: 0.2)) { StickerStore.apply(action, to: sticker, in: context) }
                pending = nil
            }
        }) { sticker in
            StickerDetailView(sticker: sticker) { pending = (sticker, $0) }
        }
    }

    /// 指に追従する、持ち上げたステッカー。天板の上では貼ったときの角度、それ以外ではまっすぐに見せる
    @ViewBuilder
    private var liftedSticker: some View {
        if let lifted = drag.lifted {
            let sticker = lifted.sticker
            StickerImage(image: sticker.iconImage, shape: sticker.shape,
                         size: drag.lidFrame.width * StickerLayout.stickerSize * sticker.size.scale, lifted: true)
                .rotationEffect(.degrees(drag.isOverLid ? sticker.rotation : 0))
                .animation(.spring(duration: 0.25), value: drag.isOverLid)
                .position(lifted.center)
                .allowsHitTesting(false)
        }
    }

    /// 離した場所で決める。天板の上ならそこに貼り、天板から台紙へ運んだなら台紙に戻す。それ以外は元の場所に戻る
    private func drop(_ lifted: StickerDrag.Lifted) {
        // 離した位置にそのまま置く（アニメーションさせると一度ずれてから戻って見える）
        var transaction = Transaction()
        transaction.disablesAnimations = true
        let lid = drag.lidFrame
        if lid.insetBy(dx: -16, dy: -16).contains(lifted.center), lid.width > 0, lid.height > 0 {
            withTransaction(transaction) {
                StickerStore.place(lifted.sticker, x: (lifted.center.x - lid.minX) / lid.width,
                                   y: (lifted.center.y - lid.minY) / lid.height, in: context)
            }
        } else if lifted.source == .lid, lifted.center.y > lid.maxY {
            withTransaction(transaction) { StickerStore.unplace(lifted.sticker, in: context) }
        }
    }
}

/// G8 ステッカー詳細
struct StickerDetailView: View {
    let sticker: Sticker
    /// 選んだ操作。呼び出し側がシートを閉じたあとで反映する
    let onAction: (StickerAction) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.label)
                        .frame(width: 36, height: 36)
                        .background(Theme.gray, in: Circle())
                }
                .accessibilityLabel("閉じる")
            }
            .padding(.top, 16)

            StickerImage(image: sticker.iconImage, shape: sticker.shape, size: 168)
                .rotationEffect(.degrees(sticker.rotation))
                .padding(.top, 8)

            Text(sticker.displayName)
                .font(.system(size: 26, weight: .heavy))
                .lineLimit(1)
                .truncationMode(.tail)
                .padding(.top, 24)
            Text(sticker.departmentAndGrade)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.sub)
                .lineLimit(1)
                .truncationMode(.tail)
                .padding(.top, 6)

            if !sticker.message.isEmpty {
                Text(sticker.message)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 16))
                    .padding(.top, 24)
            }

            HStack {
                Text("交換日時").foregroundStyle(Theme.sub)
                Spacer()
                Text(Format.dateTime(sticker.exchangedAt)).fontWeight(.semibold)
            }
            .font(.system(size: 14))
            .padding(.top, 20)

            Spacer()
            if sticker.isPlaced {
                Button("はがして台紙に戻す") { finish(.unplace) }
                    .buttonStyle(PillButtonStyle(kind: .gray))
            } else {
                Button("天板に貼る") { finish(.place) }
                    .buttonStyle(PillButtonStyle())
            }
            Button("ステッカーを削除") { confirmDelete = true }
                .buttonStyle(PillButtonStyle(kind: .danger))
                .padding(.top, 12)
                .padding(.bottom, 12)
        }
        .padding(.horizontal, 24)
        .background(Theme.background.ignoresSafeArea())
        .presentationDragIndicator(.visible)
        .alert("\(sticker.displayName)さんのステッカーを削除しますか？", isPresented: $confirmDelete) {
            Button("キャンセル", role: .cancel) {}
            Button("削除する", role: .destructive) { finish(.delete) }
        } message: {
            Text("削除すると元に戻せません。はがすだけなら台紙に残ります")
        }
    }

    private func finish(_ action: StickerAction) {
        onAction(action)
        dismiss()
    }
}
