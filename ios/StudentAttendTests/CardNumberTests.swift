import XCTest
@testable import StudentAttend

final class CardNumberTests: XCTestCase {
    func testNormalizeKeepsTenDigits() {
        XCTAssertEqual(CardNumber.normalize("1000000001"), "1000000001")
    }

    func testNormalizeStripsNonDigitsAndPads() {
        XCTAssertEqual(CardNumber.normalize("  12345\n"), "0000012345")
    }

    func testNormalizeKeepsLastTenDigits() {
        XCTAssertEqual(CardNumber.normalize("991000000001"), "1000000001")
    }

    func testNormalizeRejectsEmpty() {
        XCTAssertNil(CardNumber.normalize("abc"))
    }
}
