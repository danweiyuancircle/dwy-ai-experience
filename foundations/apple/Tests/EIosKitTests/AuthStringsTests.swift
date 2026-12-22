#if os(iOS)
import XCTest
@testable import EIosKit

final class AuthStringsTests: XCTestCase {
    func testLocalizedComponentCopyIsAvailableInBothLanguages() {
        XCTAssertEqual(AuthStrings.text("login", locale: Locale(identifier: "en")), "Sign in")
        XCTAssertEqual(AuthStrings.text("login", locale: Locale(identifier: "zh-Hans")), "登录")
        XCTAssertEqual(AuthStrings.text("googleSignIn", locale: Locale(identifier: "zh-Hans")), "通过 Google 继续")
    }
}
#endif
