import XCTest
@testable import TailRemote

final class KoreanSwitchTests: XCTestCase {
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
