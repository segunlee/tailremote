import XCTest
import CoreGraphics
@testable import TailRemote

final class KoreanSwitchTests: XCTestCase {
    func testShortcutRouting() {
        for key in 123...126 {
            XCTAssertTrue(KoreanCapture.isShortcut(.keyDown, Int64(key), [.maskControl, .maskAlternate]))
        }
        XCTAssertTrue(KoreanCapture.isShortcut(.keyDown, 12, [.maskCommand, .maskShift]))
        XCTAssertTrue(KoreanCapture.isShortcut(.keyDown, 122, []))
        XCTAssertFalse(KoreanCapture.isShortcut(.keyDown, 0, [.maskShift]))
        XCTAssertFalse(KoreanCapture.isShortcut(.flagsChanged, 59, [.maskControl]))
        XCTAssertFalse(KoreanCapture.isShortcut(.keyUp, 123, [.maskAlternate]))
    }

    func testToggle() {
        XCTAssertEqual(KoreanSwitch.target(KoreanSwitch.abc), KoreanSwitch.korean)
        XCTAssertEqual(KoreanSwitch.target(KoreanSwitch.korean), KoreanSwitch.abc)
    }

    func testRepeat() {
        var gate = KoreanSwitch()
        XCTAssertTrue(gate.accept(1))
        XCTAssertFalse(gate.accept(1.05))
        XCTAssertTrue(gate.accept(1.2))
    }
}
