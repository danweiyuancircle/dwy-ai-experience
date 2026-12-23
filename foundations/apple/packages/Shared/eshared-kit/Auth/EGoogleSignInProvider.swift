import Foundation
import GoogleSignIn

/// 公开 OAuth 标识，不含客户端密钥；serverClientID 必须等于后端验证的 audience。
public struct EGoogleSignInConfiguration: Sendable {
    public let clientID: String
    public let serverClientID: String

    /// 标识缺失、含空白或不属于 Google OAuth 客户端命名空间时拒绝配置。
    public init(clientID: String, serverClientID: String) throws {
        guard [clientID, serverClientID].allSatisfy({
            !$0.isEmpty && $0.utf8.count <= 512 && $0.hasSuffix(".apps.googleusercontent.com")
                && !$0.contains(where: { $0.isWhitespace })
        }) else { throw AuthError.invalidConfiguration }
        self.clientID = clientID
        self.serverClientID = serverClientID
    }

    /// 宿主在 CFBundleURLSchemes 注册此 scheme；共享库不修改 Info.plist。
    public var reversedURLScheme: String { clientID.split(separator: ".").reversed().joined(separator: ".") }
}

/// Google 官方 SDK 的登录适配，两端共用。不自行实现 OAuth/PKCE，只转交 ID token，账号身份以应用后端交换结果为准。
@MainActor
public final class EGoogleSignInProvider: GoogleIDTokenProviding {
    private let configuration: EGoogleSignInConfiguration
    private let requestToken: () async throws -> String

    package init<Anchor>(configuration: EGoogleSignInConfiguration,
                         presentationAnchor: @escaping () -> Anchor?,
                         present: @escaping (Anchor, @escaping (GIDSignInResult?, Error?) -> Void) -> Void) {
        self.configuration = configuration
        requestToken = {
            guard let anchor = presentationAnchor() else { throw AuthError.invalidConfiguration }
            GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: configuration.clientID,
                                                                      serverClientID: configuration.serverClientID)
            // 官方 completion 在主队列执行；只转交 String，避免非 Sendable 的 ObjC 结果跨 actor 传递。
            return try await withCheckedThrowingContinuation { continuation in
                present(anchor) { result, error in
                    if let error { continuation.resume(throwing: error) }
                    else if let token = result?.user.idToken?.tokenString, !token.isEmpty { continuation.resume(returning: token) }
                    else { continuation.resume(throwing: AuthError.invalidResponse) }
                }
            }
        }
    }

    /// 只在用户主动登录时调用，取消与 SDK 错误原样抛回宿主。
    public func signIn() async throws -> String { try await requestToken() }

    /// 只清理本 SDK 的登录状态，不撤销用户在其他 Google 应用中的授权。
    public func signOut() { GIDSignIn.sharedInstance.signOut() }

    /// 在宿主 onOpenURL / AppDelegate 中转交；返回 false 表示不是 Google 回调，由宿主继续处理。
    @discardableResult
    public func handleURL(_ url: URL) -> Bool {
        guard url.scheme == configuration.reversedURLScheme else { return false }
        return GIDSignIn.sharedInstance.handle(url)
    }
}
