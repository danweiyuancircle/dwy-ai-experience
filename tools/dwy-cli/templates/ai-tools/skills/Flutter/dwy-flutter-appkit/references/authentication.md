# 登录凭据

先按 `version-resolution.md` 确认项目是否实际包含 `dwy_sign_in`，再查同份源码的 `foundations/flutter/packages/esign-in/README.md`、公开导出及测试；提供商与 API 以该版本为准。

- 本包获取第三方凭据，应用后端验证后换发自家会话；拿到 identity token 不等于自家账户已登录。会话保存、账户绑定和注销策略属于产品。
- Apple 的姓名/邮箱可能仅首次授权返回，不用后续空值覆盖已有用户资料。authorization code 的透传与撤销按实际接口和服务端流程核对。
- 支持 `EAppleSignIn(clientId: ..., redirectUri: ...)` 的版本在 Android 需要 Apple Services ID、已注册的 HTTPS 返回地址、宿主回调 Activity 和服务端跳转。iOS 沿用 `const EAppleSignIn()`。缺少 Android 授权参数时处理 `unavailable`。
- Google 的 URL Scheme、客户端标识和平台配置由宿主完成。使用共享初始化的版本时，适配器在首次登录或登出时初始化 SDK，宿主不要重复初始化。初始化失败后允许用户重试。
- 用户取消、提供商错误和服务端验证失败分别处理；不得记录 token 或授权码。替身测试不证明 Apple/Google 控制台配置和设备登录已通过。
