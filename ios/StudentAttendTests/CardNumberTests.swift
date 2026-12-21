import XCTest
@testable import StudentAttend

final class CardNumberTests: XCTestCase {
    func testNormalizeKeepsTenDigits() {
        XCTAssertEqual(CardNumber.normalize("1000000001"), "1000000001")
    }

    func testNormalizePreservesLeadingZeros() {
        XCTAssertEqual(CardNumber.normalize("0007679246"), "0007679246")
    }

    func testNormalizeKeepsElevenDigitValue() {
        XCTAssertEqual(CardNumber.normalize("00007679246"), "00007679246")
    }

    func testNormalizeStripsNonDigitsAndPads() {
        XCTAssertEqual(CardNumber.normalize("  12345\n"), "0000012345")
    }

    func testNormalizeRejectsEmpty() {
        XCTAssertNil(CardNumber.normalize("abc"))
    }
}
