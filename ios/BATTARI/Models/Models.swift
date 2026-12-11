import Foundation
import SwiftData

/// 自分のプロフィール（端末内に1件だけ）
@Model
final class MyProfile {
    var id: UUID
    @Attribute(.unique) var uid: String
    var displayName: String
    var department: String
    var grade: Int
    var message: String
    @Attribute(.externalStorage) var iconImage: Data
    var updatedAt: Date
    /// ステッカーの形（StickerShape の rawValue）。空なら形を選べるようになる前のデータ
    var shapeRaw: String = ""
    /// ステッカーの大きさ（StickerSize の rawValue）
    var sizeRaw: String = ""
    /// ステッカーの白い縁を付けるか
    var hasBorder: Bool = true

    init(uid: String, displayName: String, department: String, grade: Int, message: String, iconImage: Data,
         shape: StickerShape = .circle, size: StickerSize = .medium, hasBorder: Bool = true) {
        self.id = UUID()
        self.uid = uid
        self.displayName = displayName
        self.department = department
        self.grade = grade
        self.message = message
        self.iconImage = iconImage
        self.updatedAt = Date()
        self.shapeRaw = shape.rawValue
        self.sizeRaw = size.rawValue
        self.hasBorder = hasBorder
    }
}

/// 交換した相手のステッカー（交換時点のプロフィールと貼り付け位置）。
/// 持っているステッカーのうち、isPlaced のものだけを天板に貼る
@Model
final class Sticker {
    var id: UUID
    @Attribute(.unique) var partnerUid: String
    var displayName: String
    var department: String
    var grade: Int
    var message: String
    @Attribute(.externalStorage) var iconImage: Data
    var exchangedAt: Date
    /// 天板の左端0.0〜右端1.0
    var positionX: Double
    /// 天板の上端0.0〜下端1.0
    var positionY: Double
    /// 度（-180〜180）。交換したときは±15度のどれかになり、G4で2本指でひねって変えられる
    var rotation: Double
    var zIndex: Int
    /// 天板に貼っているか。false なら台紙（G4）にある。位置・角度は次に貼るときの目安として残す
    var isPlaced: Bool = true
    /// 相手が選んだ形と大きさ（受け取ったままの文字列）。空なら形を選べるようになる前のデータ
    var shapeRaw: String = ""
    var sizeRaw: String = ""
    /// 相手が選んだ、白い縁を付けるか
    var hasBorder: Bool = true

    init(partnerUid: String, displayName: String, department: String, grade: Int, message: String,
         iconImage: Data, positionX: Double, positionY: Double, rotation: Double, zIndex: Int, isPlaced: Bool,
         shapeRaw: String = "", sizeRaw: String = "", hasBorder: Bool = true) {
        self.id = UUID()
        self.partnerUid = partnerUid
        self.displayName = displayName
        self.department = department
        self.grade = grade
        self.message = message
        self.iconImage = iconImage
        self.exchangedAt = Date()
        self.positionX = positionX
        self.positionY = positionY
        self.rotation = rotation
        self.zIndex = zIndex
        self.isPlaced = isPlaced
        self.shapeRaw = shapeRaw
        self.sizeRaw = sizeRaw
        self.hasBorder = hasBorder
    }
}

extension Sticker {
    /// 「（学科）　（学年）年」
    var departmentAndGrade: String { "\(department)　\(grade)年" }
}
