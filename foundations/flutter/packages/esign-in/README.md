# dwy_sign_in

提供商无关的第三方登录基础库：业务面对统一的 `DwySignInAdapter` 接口与
`DwySocialIdentity` 凭据模型，当前内置 Apple（`sign_in_with_apple`）与
Google（`google_sign_in`）实现；新增提供商（微信等）时实现一个 adapter 即可。

## 边界

- 只负责客户端凭据获取：`identityToken`（Apple identityToken / Google
  idToken）**必须**由业务后端向平台验证后换发自家会话；本库不连后端、
  不校验、不落盘、不打日志。
- Apple 的 `authorizationCode` 一并透传，供后端调用撤销接口
  （App Store 审核对提供第三方登录的 App 硬性要求可撤销）。
- 姓名/邮箱仅在用户**首次**授权时返回（Apple 尤其严格），之后为 null，
  业务层不得视为失败。
- 不定义登录按钮 UI；`sign_in_with_apple` 自带按钮组件可由业务直接使用。

## 用法

```dart
final apple = EAppleSignIn();          // 或 EGoogleSignInProvider()
try {
  final identity = await apple.signIn();
  // 把 identity.identityToken（及 Apple 的 authorizationCode）POST 给
  // 业务后端 /auth/apple 等端点，换发自家会话后再更新 UI。
} on DwySignInException catch (error) {
  // code: user_canceled / unavailable / provider_error
}
await apple.signOut(); // 客户端侧登出；后端会话注销由业务调用自家接口
```

### Apple 登录

iOS 使用 `const EAppleSignIn()`。Android 需将示例替换为在 Apple 注册的 Services ID 和 HTTPS 返回地址。

```dart
final apple = EAppleSignIn(
  clientId: 'com.example.app.service',
  redirectUri: Uri.parse('https://example.com/callbacks/sign_in_with_apple'),
);
```

Android 宿主还需按 [插件接入说明](https://pub.dev/packages/sign_in_with_apple/versions/8.2.0#android)
配置回调 Activity 和服务端跳转。缺少配置或返回地址未通过本地检查时，调用 `signIn()` 会收到
`DwySignInException`，错误码为 `unavailable`，不会拉起授权页。

### Google 登录

宿主先完成平台配置（iOS URL Scheme、Android 通过 Google 服务配置文件提供
`serverClientId`）。首次调用 `signIn()` 或 `signOut()` 时，适配器会初始化 SDK。
同一 SDK 实例的所有调用共享初始化，失败后下次操作可重试。宿主不要再自行初始化。

## 测试

```sh
flutter test
```

平台交互通过 platform interface Fake 覆盖；真机商店弹窗、真实凭据签发
由业务 App 真机验收，不在本包测试范围。
