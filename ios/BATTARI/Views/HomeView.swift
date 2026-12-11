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
        handlingStickers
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

    /// 持ち上げて運ぶ・ひねって回す操作をまとめて付けた画面
    private var handlingStickers: some View {
        let lifting: some View = collection
            .padding(.horizontal, 20)
            .overlay { liftedSticker }
        return lifting
            // 2本指でひねる。ステッカーの上だけでなく、2本の指のあいだにステッカーがあれば回せる
            .gesture(twistGesture)
            .sensoryFeedback(.selection, trigger: straightened) { old, new in old != nil && new == true }
            .sensoryFeedback(.impact(weight: .light), trigger: liftedID) { _, new in new != nil }
            .coordinateSpace(.named(StickerDrag.space))
            .environment(drag)
            .onAppear(perform: connectDrag)
    }

    private var liftedID: UUID? { drag.lifted?.sticker.id }

    private var collection: some View {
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
                Text("タップで詳細・長押しで運ぶ・2本指でひねって回す")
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
    }

    private var twistGesture: RotationRecognizer {
        RotationRecognizer { phase, point, degrees in
            switch phase {
            case .began: drag.beginTwist(at: point)
            case .changed: drag.updateTwist(degrees: degrees)
            case .ended, .cancelled: drag.endTwist()
            }
        }
    }

    /// ひねっている最中に、まっすぐ（0度）に吸い付いたか。吸い付いた瞬間に手応えを返す
    private var straightened: Bool? { drag.twist.map { $0.angle == 0 } }

    private func connectDrag() {
        drag.onTap = { selected = $0 }
        drag.onDrop = { drop($0, on: $1) }
        drag.onTwistEnd = { sticker, angle in StickerStore.rotate(sticker, to: angle, in: context) }
        drag.stickerAt = { stickerOnLid(at: $0) }
    }

    /// 指に追従する、持ち上げたステッカー。天板の上では貼ったときの角度、それ以外ではまっすぐに見せる
    @ViewBuilder
    private var liftedSticker: some View {
        if let lifted = drag.lifted {
            let sticker = lifted.sticker
            let twisting = drag.twist?.sticker.id == sticker.id
            StickerImage(image: sticker.iconImage, shape: sticker.shape,
                         size: drag.lidFrame.width * StickerLayout.stickerSize * sticker.size.scale, lifted: true)
                .rotationEffect(.degrees(drag.dropsOnLid || twisting ? drag.rotation(of: sticker) : 0))
                .animation(.spring(duration: 0.25), value: drag.dropsOnLid)
                .position(lifted.center)
                .allowsHitTesting(false)
        }
    }

    /// 指のあいだにある天板のステッカー（重なっていれば手前のもの）。真上になくても近ければ選ぶ
    private func stickerOnLid(at point: CGPoint) -> Sticker? {
        let lid = drag.lidFrame
        guard lid.insetBy(dx: -24, dy: -24).contains(point), lid.width > 0 else { return nil }
        let candidates = placed.map { sticker -> (Sticker, Double) in
            let p = StickerLayout.clamp(x: sticker.positionX, y: sticker.positionY,
                                        footprint: sticker.footprint, rotation: sticker.rotation)
            let center = CGPoint(x: lid.minX + p.x * lid.width, y: lid.minY + p.y * lid.height)
            let distance = hypot(point.x - center.x, point.y - center.y) / lid.width - sticker.footprint.radius
            return (sticker, distance)
        }
        // ステッカーの上（距離0以下）なら一番手前のもの、そうでなければ一番近いもの（天板の幅の10%以内）
        if let top = candidates.filter({ $0.1 <= 0 }).max(by: { $0.0.zIndex < $1.0.zIndex }) { return top.0 }
        return candidates.filter { $0.1 < 0.1 }.min { $0.1 < $1.1 }?.0
    }

    /// 天板の上ならそこに貼り（はみ出した分は端に寄せる）、天板から台紙へ運んだなら台紙に戻す。
    /// 台紙のステッカーを天板にかからない所で離したときは、台紙に残す
    private func drop(_ lifted: StickerDrag.Lifted, on target: StickerDrag.DropTarget) {
        // 離した位置にそのまま置く（アニメーションさせると一度ずれてから戻って見える）
        var transaction = Transaction()
        transaction.disablesAnimations = true
        let lid = drag.lidFrame
        switch target {
        case .lid where lid.width > 0 && lid.height > 0:
            withTransaction(transaction) {
                StickerStore.place(lifted.sticker, x: (lifted.center.x - lid.minX) / lid.width,
                                   y: (lifted.center.y - lid.minY) / lid.height, in: context)
            }
        case .sheet:
            withTransaction(transaction) { StickerStore.unplace(lifted.sticker, in: context) }
        default:
            break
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
