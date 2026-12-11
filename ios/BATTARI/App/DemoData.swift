#if DEBUG
import SwiftData
import UIKit

/// 起動引数 -demo YES のときに使うサンプルデータ（メモリ上のみ）
enum DemoData {
    static let uid = "demo-me"
    /// 起動引数 -demoScreen G3 など。指定した画面を開いた状態で起動する
    static var screen: String? { UserDefaults.standard.string(forKey: "demoScreen") }

    static var confirming: ExchangeManager.Phase {
        .confirming(ProfilePreview(displayName: "さとう みく", department: "情報システム専攻科", grade: 2),
                    thumbnail: ImageTools.thumbnail(ImageTools.initialIcon(for: "佐藤")), waiting: false)
    }

    /// 起動引数 -sampleStickers 30 など：端末に保存されたデータへ、交換済みのサンプルを足す。
    /// 新しく足した分は台紙に並ぶ。形と大きさはばらばらにする。
    /// UIDは固定なので、何度起動しても増えすぎない（同じ相手は上書き）。
    /// -removeSampleStickers YES で、足したサンプルをすべて消す
    @MainActor
    static func addSampleStickers(to container: ModelContainer) {
        let context = container.mainContext
        if UserDefaults.standard.bool(forKey: "removeSampleStickers") {
            let samples = (try? context.fetch(FetchDescriptor<Sticker>()))?.filter { $0.partnerUid.hasPrefix("sample-") } ?? []
            samples.forEach(context.delete)
            try? context.save()
            return
        }
        let count = UserDefaults.standard.integer(forKey: "sampleStickers")
        guard count > 0 else { return }
        let families = ["佐藤", "鈴木", "高橋", "伊藤", "渡辺", "山本", "中村", "小林", "加藤", "吉田", "山田", "松本", "井上", "木村"]
        let givens = ["みく", "そうた", "ゆい", "れん", "あおい", "はると", "さくら", "ゆうと", "ひなた", "こはる"]
        let messages = ["よろしくお願いします！", "Unityでゲーム作ってます", "", "話しかけてください", "イラスト描きます！"]
        for i in 0..<count {
            let family = families[i % families.count]
            let name = "\(family) \(givens[(i * 3) % givens.count])"
            let profile = ProfilePayload(uid: "sample-\(i)", displayName: name,
                                         department: Departments.all[i % Departments.all.count], grade: i % 4 + 1,
                                         message: messages[i % messages.count],
                                         shape: StickerShape.allCases[i % 3].rawValue,
                                         size: StickerSize.allCases[(i * 2 + 1) % 3].rawValue,
                                         border: i % 4 != 2)
            // 苗字が同じでも見分けられるよう、色は通し番号で変える
            _ = try? StickerStore.saveReceived(profile, icon: ImageTools.initialIcon(for: "\(family)\(i)"), in: context)
        }
        try? context.save()
    }

    @MainActor
    static func container() -> ModelContainer {
        let container = try! ModelContainer(for: MyProfile.self, Sticker.self,
                                            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        context.insert(MyProfile(uid: uid, displayName: "田中 けいと", department: "情報システム専攻科", grade: 3,
                                 message: "Swiftでアプリ作ってます。話しかけてください！",
                                 iconImage: ImageTools.initialIcon(for: "田中")))
        let names = ["佐藤 みく", "鈴木 そうた", "高橋 ゆい", "伊藤 れん", "渡辺 あおい", "山本 はると", "中村 さくら", "小林 ゆうと"]
        for (i, name) in names.enumerated() {
            // 形と大きさがばらばらになるように割り振る
            let profile = ProfilePayload(uid: "demo-\(i)", displayName: name, department: Departments.all[i % Departments.all.count],
                                         grade: i % 4 + 1, message: i % 2 == 0 ? "よろしくお願いします！" : "",
                                         shape: StickerShape.allCases[i % 3].rawValue,
                                         size: StickerSize.allCases[(i * 2 + 1) % 3].rawValue,
                                         border: i % 4 != 2)
            if let sticker = try? StickerStore.saveReceived(profile, icon: ImageTools.initialIcon(for: name), in: context), i < 3 {
                StickerStore.placeAtFreeSpot(sticker, in: context) // 残りは台紙に残しておく
            }
        }
        return container
    }
}
#endif
