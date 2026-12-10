import SwiftData
import SwiftUI

/// G5（交換待機）→ G6（交換確認）→ G5に戻る。受け取ったステッカーは台紙に並べ、G4で選んで貼る
struct ExchangeFlowView: View {
    let profile: MyProfile
    @EnvironmentObject private var auth: AuthService
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @StateObject private var manager = ExchangeManager()
    /// 直前に受け取ったステッカー（G5に表示する）
    @State private var received: ReceivedNotice?
    @State private var saveError: String?

    var body: some View {
        Group {
            switch manager.phase {
            case let .searching(lastEnd):
                SearchingView(profile: profile, radio: manager.radio, lastEnd: saveError ?? lastEnd,
                              received: received, onClose: close)
            case let .confirming(preview, thumbnail, waiting):
                ConfirmView(preview: preview, thumbnail: thumbnail, waiting: waiting, transferring: false,
                            onAccept: manager.accept, onDecline: manager.decline)
            case .transferring:
                ConfirmView(preview: lastPreview, thumbnail: lastThumbnail, waiting: true, transferring: true,
                            onAccept: {}, onDecline: manager.decline)
            case .completed:
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task {
            #if DEBUG
            if let screen = DemoData.screen {
                if screen == "G5r", let s = try? context.fetch(FetchDescriptor<Sticker>()).first {
                    received = ReceivedNotice(name: s.displayName, icon: s.iconImage, shape: s.shape, placed: false)
                }
                if screen == "G6" { manager.debugShow(DemoData.confirming) }
                if screen != "G5" && screen != "G5r" { return }
            }
            #endif
            // 開いた時点でアカウント状態を確認する。無効化・削除されていればログアウトしてG1へ
            if await auth.checkAccount() == .revoked { return close() }
            manager.start(as: ExchangeManager.Me(
                preview: ProfilePreview(displayName: profile.displayName, department: profile.department, grade: profile.grade,
                                        shape: profile.shape.rawValue, size: profile.size.rawValue),
                thumbnail: ImageTools.thumbnail(profile.iconImage),
                profile: ProfilePayload(uid: profile.uid, displayName: profile.displayName, department: profile.department,
                                        grade: profile.grade, message: profile.message,
                                        shape: profile.shape.rawValue, size: profile.size.rawValue),
                icon: profile.iconImage))
        }
        .onChange(of: manager.phase) { _, phase in
            switch phase {
            case let .confirming(preview, thumbnail, _):
                lastPreview = preview
                lastThumbnail = thumbnail
                saveError = nil
                received = nil
            case let .completed(data):
                // 台紙に置いて（貼ってある相手なら天板のまま更新して）、続けて次の相手を探す
                do {
                    let sticker = try StickerStore.saveReceived(data.profile, icon: data.icon, in: context)
                    received = ReceivedNotice(name: sticker.displayName, icon: sticker.iconImage,
                                              shape: sticker.shape, placed: sticker.isPlaced)
                } catch {
                    saveError = "ステッカーを保存できませんでした"
                }
                manager.resume()
            default: break
            }
        }
        .onDisappear { manager.stop() }
    }

    @State private var lastPreview = ProfilePreview(displayName: "", department: "", grade: 1)
    @State private var lastThumbnail = Data()

    private func close() {
        manager.stop()
        dismiss()
    }
}

// MARK: - G5 交換待機

struct SearchingView: View {
    let profile: MyProfile
    let radio: ExchangeManager.Radio
    let lastEnd: String?
    let received: ReceivedNotice?
    let onClose: () -> Void
    @State private var pulse = false

    private var radioOK: Bool { radio == .poweredOn }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onClose) {
                    Label("閉じる", systemImage: "xmark").font(.system(size: 17, weight: .bold))
                }
                .foregroundStyle(.white)
                Spacer()
            }
            .padding(.top, 8)

            Text("相手のスマホに近づけてください")
                .font(.system(size: 22, weight: .heavy))
                .padding(.top, 24)
            Text("スマホ同士をくっつけるくらいの距離で\n相手が見つかります")
                .font(.system(size: 15))
                .foregroundStyle(.white.opacity(0.75))
                .multilineTextAlignment(.center)
                .padding(.top, 10)
            if let received {
                ReceivedBanner(notice: received)
                    .padding(.top, 16)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            } else if let lastEnd {
                Text(lastEnd)
                    .font(.system(size: 14, weight: .bold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(.white.opacity(0.18), in: Capsule())
                    .padding(.top, 12)
            }

            Spacer()
            ZStack {
                ForEach(0..<3) { i in
                    Circle()
                        .stroke(.white.opacity(0.35), lineWidth: 1.5)
                        .frame(width: 150, height: 150)
                        .scaleEffect(pulse && radioOK ? 2.2 : 1)
                        .opacity(pulse && radioOK ? 0 : 0.9)
                        .animation(radioOK ? .easeOut(duration: 2.4).repeatForever(autoreverses: false).delay(Double(i) * 0.8) : .default,
                                   value: pulse)
                }
                StickerImage(image: profile.iconImage, shape: profile.shape, size: 130)
            }
            .frame(height: 320)
            Text(radioOK ? "探しています…" : "Bluetoothを使えません")
                .font(.system(size: 16, weight: .bold))
            Spacer()

            HStack(alignment: .top, spacing: 12) {
                Image(systemName: radioOK ? "dot.radiowaves.left.and.right" : "exclamationmark.triangle.fill")
                VStack(alignment: .leading, spacing: 6) {
                    Text(radioMessage).fixedSize(horizontal: false, vertical: true)
                    if radio == .poweredOff || radio == .unauthorized {
                        Button("設定を開く") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                        }
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(.white)
                        .underline()
                    }
                }
                Spacer(minLength: 0)
            }
            .font(.system(size: 14, weight: .medium))
            .padding(16)
            .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 16))
            .padding(.bottom, 16)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 24)
        .background(Theme.deepGradient.ignoresSafeArea())
        .animation(.spring(duration: 0.35), value: received)
        .onAppear { pulse = true }
    }

    private var radioMessage: String {
        switch radio {
        case .poweredOn: return "Bluetooth：オン　／　お互いにこの画面を開いてください"
        case .poweredOff: return "Bluetoothをオンにしてください"
        case .unauthorized: return "Bluetoothの使用が許可されていません。設定アプリで許可してください"
        case .unsupported: return "この端末はBluetooth Low Energyに対応していません"
        case .unknown: return "Bluetoothの状態を確認しています…"
        }
    }
}

// MARK: - G6 交換確認

struct ConfirmView: View {
    let preview: ProfilePreview
    let thumbnail: Data
    let waiting: Bool
    let transferring: Bool
    let onAccept: () -> Void
    let onDecline: () -> Void

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                Theme.deepGradient.ignoresSafeArea()
                UnevenRoundedRectangle(topLeadingRadius: 36, topTrailingRadius: 36)
                    .fill(Theme.background)
                    .padding(.top, geo.size.height * 0.34)
                    .ignoresSafeArea(edges: .bottom)

                VStack(spacing: 0) {
                    Text("相手が見つかりました！")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.top, geo.size.height * 0.1)
                    // uid はまだ届いていないので、形が無い（古いアプリの）相手は丸で見せる
                    StickerImage(image: thumbnail, shape: StickerShape(rawValue: preview.shape ?? "") ?? .circle, size: 150)
                        .padding(.top, 28)
                    Text(preview.displayName)
                        .font(.system(size: 26, weight: .heavy))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(.top, 20)
                    Text("\(preview.department)　\(preview.grade)年")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.sub)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(.top, 6)
                    Text("ステッカーを交換しますか？")
                        .font(.system(size: 18, weight: .heavy))
                        .padding(.top, 28)
                    HStack(spacing: 8) {
                        if waiting { ProgressView().controlSize(.small) }
                        Text(transferring ? "交換しています…" : waiting ? "相手の承認を待っています" : "お互いが「交換する」を押すと交換されます")
                    }
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.label)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Theme.gray, in: RoundedRectangle(cornerRadius: 14))
                    .padding(.top, 14)

                    Spacer()
                    Button("交換する", action: onAccept)
                        .buttonStyle(PillButtonStyle())
                        .disabled(waiting) // 二重に送らない
                    Button("やめる", action: onDecline)
                        .buttonStyle(PillButtonStyle(kind: .gray))
                        .disabled(transferring)
                        .padding(.top, 12)
                        .padding(.bottom, 12)
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 24)
            }
        }
    }
}

// MARK: - G5 に出す「受け取りました」

/// 交換で受け取ったステッカーの知らせ
struct ReceivedNotice: Equatable {
    let name: String
    let icon: Data
    let shape: StickerShape
    /// 天板に貼ってある相手と再交換したとき（天板のまま更新される）
    let placed: Bool
}

struct ReceivedBanner: View {
    let notice: ReceivedNotice

    var body: some View {
        HStack(spacing: 12) {
            StickerImage(image: notice.icon, shape: notice.shape, size: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text("ステッカーをもらいました")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white.opacity(0.8))
                Text("\(notice.name)さん")
                    .font(.system(size: 17, weight: .heavy))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(notice.placed ? "天板のステッカーを新しくしました" : "台紙に入れました。ホームで貼れます")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }
}
