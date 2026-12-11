import XCTest

/// G4 で、天板と台紙のあいだをステッカーが同じ操作（長押しで持ち上げて運ぶ）で動くことを確かめる
final class StickerDragUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-demo", "YES", "-demoScreen", "G4"]
        app.launch()
    }

    private func sticker(_ name: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "\(name)さんのステッカー")).firstMatch
    }

    private var lid: XCUIElement { app.descendants(matching: .any)["lid"] }
    private var sheet: XCUIElement { app.descendants(matching: .any)["sheet"] }

    private func liftAndDrop(_ element: XCUIElement, to point: XCUICoordinate) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.6, thenDragTo: point, withVelocity: .slow, thenHoldForDuration: 0.3)
    }

    func testSheetStickerCanBeCarriedOntoLid() {
        let s = sticker("伊藤 れん")
        XCTAssertTrue(s.waitForExistence(timeout: 5))
        XCTAssertTrue(sheet.frame.contains(s.frame.center))
        let target = lid.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.3))
        liftAndDrop(s, to: target)
        let moved = sticker("伊藤 れん")
        XCTAssertTrue(lid.frame.contains(moved.frame.center), "天板に貼られる")
        XCTAssertEqual(moved.frame.center.x, target.screenPoint.x, accuracy: 12, "離した位置に貼られる")
    }

    func testLidStickerCanBeCarriedBackToSheet() {
        let s = sticker("佐藤 みく")
        XCTAssertTrue(s.waitForExistence(timeout: 5))
        XCTAssertTrue(lid.frame.contains(s.frame.center))
        liftAndDrop(s, to: sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)))
        XCTAssertTrue(sheet.frame.contains(sticker("佐藤 みく").frame.center), "台紙に戻る")
    }

    /// 端に寄せようとして天板の外まで引っぱっても、取り消されずに端へぴったり付く
    func testStickerReachesLidEdgeEvenWhenOvershooting() {
        let s = sticker("佐藤 みく")
        XCTAssertTrue(s.waitForExistence(timeout: 5))
        liftAndDrop(s, to: lid.coordinate(withNormalizedOffset: CGVector(dx: 1.08, dy: 0.5)))
        // 佐藤さんは丸なので、外枠＝見た目のふち
        XCTAssertEqual(sticker("佐藤 みく").frame.maxX, lid.frame.maxX, accuracy: 1.5, "右端にぴったり付く")
        liftAndDrop(sticker("佐藤 みく"), to: lid.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: -0.1)))
        XCTAssertEqual(sticker("佐藤 みく").frame.minY, lid.frame.minY, accuracy: 1.5, "上端にぴったり付く")
    }

    /// 2本指でひねると角度が変わる
    func testTwistRotatesSticker() {
        let s = sticker("佐藤 みく")
        XCTAssertTrue(s.waitForExistence(timeout: 5))
        let before = Int((s.value as? String)?.dropLast() ?? "") ?? 0
        s.rotate(.pi / 4, withVelocity: 1)
        let after = Int((sticker("佐藤 みく").value as? String)?.dropLast() ?? "") ?? 0
        XCTAssertGreaterThan(abs(after - before), 20, "回る（\(before)度 → \(after)度）")
    }

    func testTapOpensDetailOnBothPlaces() {
        let onLid = sticker("佐藤 みく")
        XCTAssertTrue(onLid.waitForExistence(timeout: 5))
        onLid.tap()
        XCTAssertTrue(app.buttons["はがして台紙に戻す"].waitForExistence(timeout: 3))
        app.buttons["閉じる"].tap()
        let onSheet = sticker("伊藤 れん")
        XCTAssertTrue(onSheet.waitForExistence(timeout: 3))
        onSheet.tap()
        XCTAssertTrue(app.buttons["天板に貼る"].waitForExistence(timeout: 3))
    }
}

/// 台紙にステッカーが多いとき
final class StickerSheetScrollUITests: XCTestCase {
    func testSheetScrollsVertically() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "YES", "-demoScreen", "G4", "-sampleStickers", "30"]
        app.launch()
        let sheet = app.descendants(matching: .any)["sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        let first = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "小林 ゆうとさんのステッカー")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        let before = first.frame.minY
        // ステッカーの上から指を動かしてもスクロールする
        sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
            .press(forDuration: 0.05, thenDragTo: sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)))
        XCTAssertLessThan(first.frame.minY, before - 50, "台紙が上へスクロールする")
    }
}

private extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
}
