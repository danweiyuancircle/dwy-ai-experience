#if os(iOS)
import UIKit
import ESharedKit
import GoogleSignIn

extension EGoogleSignInProvider {
    /// 登录时由宿主提供当前可呈现的控制器，避免在多窗口环境中选错界面。
    public convenience init(configuration: EGoogleSignInConfiguration,
                            presentationAnchor: @escaping () -> UIViewController?) {
        self.init(configuration: configuration, presentationAnchor: presentationAnchor) { anchor, completion in
            GIDSignIn.sharedInstance.signIn(withPresenting: anchor, completion: completion)
        }
    }
}
#endif
