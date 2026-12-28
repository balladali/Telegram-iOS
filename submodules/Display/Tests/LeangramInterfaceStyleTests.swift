import XCTest
@testable import Display

final class LeangramInterfaceStyleTests: XCTestCase {
    func testFreshInstallAndUnknownStyleUseClassicBlur() {
        XCTAssertEqual(LeangramInterfaceStyle.resolve(isLeangram: true, stored: nil), .classicBlur)
        XCTAssertEqual(LeangramInterfaceStyle.resolve(isLeangram: true, stored: "unknown"), .classicBlur)
    }

    func testStylesRoundTripAndDoNotAffectOtherClients() {
        for style in LeangramInterfaceStyle.allCases {
            XCTAssertEqual(LeangramInterfaceStyle.resolve(isLeangram: true, stored: style.rawValue), style)
            XCTAssertEqual(LeangramInterfaceStyle.resolve(isLeangram: false, stored: style.rawValue), .liquidGlass)
        }
    }
}
