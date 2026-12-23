import EMacKit
import XCTest

final class EGoogleSignInProviderTests: XCTestCase {
    func testConfigurationRejectsMissingOrForeignIdentifiers() throws {
        for (client, server) in [(String(repeating: "a", count: 513) + ".apps.googleusercontent.com", "server.apps.googleusercontent.com"),
                                 ("", "server.apps.googleusercontent.com"),
                                 ("client.apps.googleusercontent.com", "server.example.com"),
                                 ("client .apps.googleusercontent.com", "server.apps.googleusercontent.com")] {
            XCTAssertThrowsError(try EGoogleSignInConfiguration(clientID: client, serverClientID: server))
        }
        let config = try EGoogleSignInConfiguration(clientID: "123-abc.apps.googleusercontent.com",
                                                    serverClientID: "server.apps.googleusercontent.com")
        XCTAssertEqual(config.reversedURLScheme, "com.googleusercontent.apps.123-abc")
    }

    @MainActor
    func testProviderRequiresPresentationAnchorAndIgnoresForeignCallbacks() async throws {
        let config = try EGoogleSignInConfiguration(clientID: "client.apps.googleusercontent.com",
                                                    serverClientID: "server.apps.googleusercontent.com")
        let provider = EGoogleSignInProvider(configuration: config, presentationAnchor: { nil })
        XCTAssertFalse(provider.handleURL(URL(string: "contextkit://settings")!))
        do {
            _ = try await provider.signIn()
            XCTFail("没有呈现位置不能发起登录")
        } catch AuthError.invalidConfiguration {} catch { XCTFail("unexpected error: \(error)") }
    }
}
