#if os(macOS)
import XCTest
import SwiftUI
@testable import EDesignCore

@MainActor
final class FeedbackContactTests: XCTestCase {
    func testPresetOrderAndAction() throws {
        let url = try XCTUnwrap(URL(string: "https://example.com/community"))
        let contacts: [EFeedbackContact] = [.discord(url), .qqGroup("123"), .wechat("support"), .email("help@example.com")]
        XCTAssertEqual(contacts.map(\.id), ["feedback.discord", "feedback.qqGroup", "feedback.wechat", "feedback.email"])
        guard case .open(url) = contacts[0].action, case .copy("123") = contacts[1].action,
              case .copy("support") = contacts[2].action, case .email("help@example.com") = contacts[3].action
        else { return XCTFail("Preset actions changed") }
        let custom = EFeedbackContact(id: "custom", title: Text("Chat"), action: .copy("42"), image: Image("Chat"))
        XCTAssertNotNil(custom.image)
    }

    func testMailDraftEscapesFieldsAndRejectsHeaderInjection() throws {
        let url = try XCTUnwrap(EFeedbackContact.mailURL("a+b@example.com", subject: "A & B?", body: "1+2\n&cc=other"))
        let parts = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(parts.scheme, "mailto")
        XCTAssertEqual(parts.path, "a+b@example.com")
        XCTAssertEqual(parts.queryItems, [.init(name: "subject", value: "A & B?"), .init(name: "body", value: "1+2\n&cc=other")])
        for address in ["", "not-an-email", "a@example.com?bcc=b@example.com", "a@example.com\nCc: b@example.com"] {
            XCTAssertNil(EFeedbackContact.mailURL(address, subject: "", body: ""))
        }
    }

    func testLinkPolicyAndCopyFallback() throws {
        for value in ["file:///tmp/item", "javascript:alert(1)", "https://user@example.com", "mailto:", "https:/bad",
                      "mailto:help@example.com?bcc=other@example.com", "mailto:help@example.com?subject=a%0ACc:other@example.com"] {
            let url = try XCTUnwrap(URL(string: value))
            XCTAssertFalse(EFeedbackContact.canOpen(url))
        }
        let mail = try XCTUnwrap(URL(string: "mailto:help@example.com?subject=test"))
        XCTAssertTrue(EFeedbackContact.canOpen(mail))
        XCTAssertEqual(EFeedbackContact.copyValue(for: mail), "help@example.com")
        let web = try XCTUnwrap(URL(string: "https://example.com/help"))
        XCTAssertTrue(EFeedbackContact.canOpen(web))
        XCTAssertEqual(EFeedbackContact.copyValue(for: web), web.absoluteString)
    }
}
#endif
