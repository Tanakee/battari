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

    /// 天板の端までぴったり寄せられる
    func testStickerReachesLidEdge() {
        let s = sticker("佐藤 みく")
        XCTAssertTrue(s.waitForExistence(timeout: 5))
        liftAndDrop(s, to: lid.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5)))
        let f = sticker("佐藤 みく").frame
        // 回転している分、外枠は少し広く見えるので数ptの余裕をみる
        XCTAssertLessThan(f.minX - lid.frame.minX, 6, "左端に付く")
        XCTAssertGreaterThanOrEqual(f.minX - lid.frame.minX, -6, "はみ出さない")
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

private extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
}
