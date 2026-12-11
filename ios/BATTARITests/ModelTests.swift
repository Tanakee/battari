import SwiftData
import XCTest
@testable import BATTARI

final class ValidationTests: XCTestCase {
    func testStudentId() {
        XCTAssertEqual(Validation.studentId("  s2301234 "), .valid("s2301234"))
        XCTAssertEqual(Validation.studentId(""), .empty)
        XCTAssertEqual(Validation.studentId("   "), .empty)
        XCTAssertEqual(Validation.studentId("s23-01"), .format)
        XCTAssertEqual(Validation.studentId("ｓ２３"), .format, "全角は不可")
        XCTAssertEqual(Validation.studentId(String(repeating: "a", count: 21)), .format)
        XCTAssertEqual(Validation.studentEmail("S2301234"), "s2301234@s.asojuku.ac.jp")
    }

    func testDisplayNameAndOtp() {
        XCTAssertEqual(Validation.displayName("  たなか  "), "たなか")
        XCTAssertNil(Validation.displayName("   "))
        XCTAssertTrue(Validation.isOtp("012345"))
        XCTAssertFalse(Validation.isOtp("12345"))
        XCTAssertFalse(Validation.isOtp("１２３４５６"), "全角数字は不可")
        XCTAssertEqual(Validation.truncated("あいうえお", to: 3), "あいう")
    }

    func testFormat() {
        XCTAssertEqual(Format.stickerCount(12), "12")
        XCTAssertEqual(Format.stickerCount(9999), "9999")
        XCTAssertEqual(Format.stickerCount(10_000), "9999+")
    }
}

final class StickerLayoutTests: XCTestCase {
    func testFirstStickerGoesToCenter() {
        let p = StickerLayout.freePosition(existing: [])
        XCTAssertEqual(p.x, 0.5)
        XCTAssertEqual(p.y, 0.5)
    }

    func testFreePositionAvoidsExistingAndStaysOnLid() {
        let small = StickerFootprint(shape: .circle, size: .small)
        let large = StickerFootprint(shape: .capsule, size: .large)
        let existing = [(x: 0.5, y: 0.5, footprint: large), (x: 0.2, y: 0.2, footprint: small)]
        let p = StickerLayout.freePosition(existing: existing, for: large)
        let r = StickerLayout.range(for: large)
        XCTAssertTrue(r.x.contains(p.x))
        XCTAssertTrue(r.y.contains(p.y))
        for e in existing {
            XCTAssertGreaterThan(hypot(e.x - p.x, (e.y - p.y) / StickerLayout.lidAspect), e.footprint.radius + large.radius)
        }
    }

    /// 大きいステッカーほど、端に寄せられる範囲が狭い（天板からはみ出さない）
    func testClampDependsOnSize() {
        let small = StickerLayout.clamp(x: -1, y: 2, footprint: StickerFootprint(shape: .circle, size: .small))
        let large = StickerLayout.clamp(x: -1, y: 2, footprint: StickerFootprint(shape: .capsule, size: .large))
        XCTAssertLessThan(small.x, large.x)
        XCTAssertGreaterThan(small.y, large.y)
        let f = StickerFootprint(shape: .capsule, size: .large)
        XCTAssertGreaterThanOrEqual(large.x - f.halfWidth(rotation: 15), -1e-9)
        XCTAssertLessThanOrEqual(large.y + f.halfHeight(rotation: 15) * StickerLayout.lidAspect, 1 + 1e-9)
    }

    /// まっすぐ貼ったステッカーは、ふちが天板のふちに付くところまで寄せられる
    func testClampReachesEdge() {
        let f = StickerFootprint(shape: .rounded, size: .medium)
        let p = StickerLayout.clamp(x: -1, y: 2, footprint: f, rotation: 0)
        XCTAssertEqual(p.x, f.width / 2, accuracy: 1e-9)
        XCTAssertEqual(p.y, 1 - f.height / 2 * StickerLayout.lidAspect, accuracy: 1e-9)
        // 傾けた分だけ外枠が広がる
        XCTAssertGreaterThan(StickerLayout.clamp(x: -1, y: 0.5, footprint: f, rotation: 12).x, p.x)
    }

    func testNormalizedRotation() {
        XCTAssertEqual(StickerLayout.normalizedRotation(190), -170, accuracy: 1e-9)
        XCTAssertEqual(StickerLayout.normalizedRotation(-200), 160, accuracy: 1e-9)
        XCTAssertEqual(StickerLayout.normalizedRotation(363), 0, "0度の近くはまっすぐにそろえる")
        XCTAssertEqual(StickerLayout.normalizedRotation(-3.5), 0)
        XCTAssertEqual(StickerLayout.normalizedRotation(30), 30, accuracy: 1e-9)
    }

    /// 傾けた角丸・横長は、角の丸みの分だけ外接する四角より内側まで寄せられる
    func testExtentIsExactForRoundedShapes() {
        // 横長（両端が半円）を回すと、端から端までは「直線部分を回した長さ＋半円の半径」
        let capsule = StickerFootprint(shape: .capsule, size: .large)
        let t = 15.0 * .pi / 180
        let r = capsule.height / 2
        XCTAssertEqual(capsule.halfWidth(rotation: 15), (capsule.width / 2 - r) * cos(t) + r, accuracy: 1e-9)
        XCTAssertLessThan(capsule.halfWidth(rotation: 15), (capsule.width * cos(t) + capsule.height * sin(t)) / 2)
        // 丸は回しても変わらない
        let circle = StickerFootprint(shape: .circle, size: .small)
        XCTAssertEqual(circle.halfWidth(rotation: 37), circle.width / 2, accuracy: 1e-9)
    }

    /// 90度回した横長は、縦長として天板に収まる
    func testExtentFollowsLargeRotation() {
        let f = StickerFootprint(shape: .capsule, size: .medium)
        XCTAssertEqual(f.halfWidth(rotation: 90), f.height / 2, accuracy: 1e-9)
        XCTAssertEqual(f.halfWidth(rotation: -180), f.width / 2, accuracy: 1e-9)
    }

    func testShapeAndSizeFallbacks() {
        XCTAssertEqual(StickerShape(raw: "capsule", fallbackKey: "x"), .capsule)
        // 知らない形（新しいアプリから届いたもの）や、形の無い古いデータは、以前と同じくUIDから決める
        let legacy = StickerShape(raw: nil, fallbackKey: "uid-1")
        XCTAssertEqual(StickerShape(raw: "star", fallbackKey: "uid-1"), legacy)
        XCTAssertEqual(StickerSize(raw: nil), .medium)
        XCTAssertEqual(StickerSize(raw: "huge"), .medium)
        // 横長でも面積は同じ
        let d = StickerShape.capsule.dimensions(side: 10)
        XCTAssertEqual(d.width * d.height, 100, accuracy: 1e-9)
    }
}

@MainActor
final class StickerStoreTests: XCTestCase {
    private func context() throws -> ModelContext {
        let container = try ModelContainer(for: MyProfile.self, Sticker.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        return ModelContext(container)
    }

    private func payload(_ uid: String, name: String = "あいう") -> ProfilePayload {
        ProfilePayload(uid: uid, displayName: name, department: "情報工学科", grade: 2, message: "")
    }

    func testSaveAssignsTopZIndexAndKeepsInCollection() throws {
        let ctx = try context()
        let a = try StickerStore.saveReceived(payload("a"), icon: Data([1]), in: ctx)
        let b = try StickerStore.saveReceived(payload("b"), icon: Data([2]), in: ctx)
        XCTAssertEqual(a.zIndex, 1)
        XCTAssertEqual(b.zIndex, 2)
        XCTAssertTrue((-15...15).contains(b.rotation))
        XCTAssertFalse(a.isPlaced, "受け取ったステッカーは台紙に並べる")
    }

    func testReExchangeOverwritesSamePartner() throws {
        let ctx = try context()
        try StickerStore.saveReceived(payload("a", name: "旧"), icon: Data([1]), in: ctx)
        try StickerStore.saveReceived(payload("b"), icon: Data([2]), in: ctx)
        let again = try StickerStore.saveReceived(payload("a", name: "新"), icon: Data([3]), in: ctx)
        let all = try ctx.fetch(FetchDescriptor<Sticker>())
        XCTAssertEqual(all.count, 2)
        XCTAssertEqual(again.displayName, "新")
        XCTAssertEqual(again.iconImage, Data([3]))
        XCTAssertEqual(again.zIndex, 3, "最前面に出す")
    }

    func testReExchangeKeepsPlacedSticker() throws {
        let ctx = try context()
        let a = try StickerStore.saveReceived(payload("a"), icon: Data([1]), in: ctx)
        StickerStore.place(a, x: 0.3, y: 0.4, in: ctx)
        let again = try StickerStore.saveReceived(payload("a"), icon: Data([2]), in: ctx)
        XCTAssertTrue(again.isPlaced)
        XCTAssertEqual(again.positionX, 0.3, accuracy: 1e-9, "貼っていた位置はそのまま")
    }

    func testPlaceBringsToFront() throws {
        let ctx = try context()
        let a = try StickerStore.saveReceived(payload("a"), icon: Data([1]), in: ctx)
        try StickerStore.saveReceived(payload("b"), icon: Data([2]), in: ctx)
        StickerStore.place(a, x: 0.3, y: 0.4, in: ctx)
        XCTAssertEqual(a.zIndex, 3)
        XCTAssertEqual(a.positionX, 0.3, accuracy: 1e-9)
        XCTAssertTrue(a.isPlaced)
    }

    func testUnplaceKeepsStickerAndDeleteRemovesIt() throws {
        let ctx = try context()
        let a = try StickerStore.saveReceived(payload("a"), icon: Data([1]), in: ctx)
        StickerStore.placeAtFreeSpot(a, in: ctx)
        XCTAssertTrue(a.isPlaced)
        StickerStore.unplace(a, in: ctx)
        XCTAssertFalse(a.isPlaced)
        XCTAssertEqual(try ctx.fetch(FetchDescriptor<Sticker>()).count, 1)
        StickerStore.delete(a, in: ctx)
        XCTAssertEqual(try ctx.fetch(FetchDescriptor<Sticker>()).count, 0)
    }

    func testSaveKeepsSenderShapeAndSize() throws {
        let ctx = try context()
        var p = payload("a")
        p.shape = "capsule"
        p.size = "large"
        let a = try StickerStore.saveReceived(p, icon: Data([1]), in: ctx)
        XCTAssertEqual(a.shape, .capsule)
        XCTAssertEqual(a.size, .large)
        // 再交換で相手が形を変えていたら、新しい形にする
        p.shape = "rounded"
        p.size = "small"
        let again = try StickerStore.saveReceived(p, icon: Data([2]), in: ctx)
        XCTAssertEqual(again.shape, .rounded)
        XCTAssertEqual(again.size, .small)
    }

    func testSaveKeepsSenderBorderChoice() throws {
        let ctx = try context()
        var p = payload("a")
        XCTAssertTrue(try StickerStore.saveReceived(p, icon: Data([1]), in: ctx).hasBorder, "縁を送らない古いアプリからは縁あり")
        p.border = false
        XCTAssertFalse(try StickerStore.saveReceived(p, icon: Data([2]), in: ctx).hasBorder)
    }

    func testRotateKeepsStickerOnLid() throws {
        let ctx = try context()
        var p = payload("a")
        p.shape = "capsule"
        p.size = "large"
        let a = try StickerStore.saveReceived(p, icon: Data([1]), in: ctx)
        StickerStore.place(a, x: 0, y: 0.5, in: ctx)
        StickerStore.rotate(a, to: 0, in: ctx)
        let left = a.positionX
        // 縦に起こしても天板からはみ出さず、はみ出さない限り位置はそのまま
        StickerStore.rotate(a, to: 90, in: ctx)
        XCTAssertEqual(a.rotation, 90, accuracy: 1e-9)
        XCTAssertGreaterThanOrEqual(a.positionX - a.footprint.halfWidth(rotation: 90), -1e-9)
        XCTAssertEqual(a.positionX, left, accuracy: 1e-9, "位置は勝手に動かさない（はみ出すときだけ寄せる）")
    }

    func testFreeSpotIgnoresUnplacedStickers() throws {
        let ctx = try context()
        let a = try StickerStore.saveReceived(payload("a"), icon: Data([1]), in: ctx)
        let b = try StickerStore.saveReceived(payload("b"), icon: Data([2]), in: ctx)
        // どちらも貼っていないので、空いている位置の計算では同じ候補になる（ずらしの分だけ違う）
        XCTAssertEqual(a.positionX, b.positionX, accuracy: 0.061)
        XCTAssertEqual(a.positionY, b.positionY, accuracy: 0.061)
    }
}
