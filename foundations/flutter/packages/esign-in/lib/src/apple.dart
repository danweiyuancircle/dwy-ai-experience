import 'package:flutter/foundation.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'adapters.dart';
import 'models.dart';

/// 基于 `sign_in_with_apple` 的 Apple 登录实现。
///
/// Apple 只在**首次**授权返回姓名与邮箱，之后登录这些字段为 null，
/// 这是平台行为，业务层不得视为失败。
class EAppleSignIn implements DwySignInAdapter {
  /// Android 需同时提供 Apple Services ID 和注册的 HTTPS 返回地址。
  /// iOS 走系统授权，不读取这两个参数。
  const EAppleSignIn({this.clientId, this.redirectUri});

  final String? clientId;
  final Uri? redirectUri;

  WebAuthenticationOptions? _webOptions() {
    if (!kIsWeb && defaultTargetPlatform != TargetPlatform.android) return null;
    final id = clientId;
    final uri = redirectUri;
    if (id == null ||
        id.isEmpty ||
        id.contains(RegExp(r'\s')) ||
        uri == null ||
        !uri.isScheme('https') ||
        !uri.host.contains('.') ||
        uri.host.contains(':') ||
        RegExp(r'^[\d.]+$').hasMatch(uri.host) ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment) {
      throw const DwySignInException(
        'unavailable',
        'Apple 登录需要有效的 Services ID 和 HTTPS 返回地址',
      );
    }
    return WebAuthenticationOptions(clientId: id, redirectUri: uri);
  }

  @override
  String get provider => 'apple';

  @override
  Future<DwySocialIdentity> signIn() async {
    final options = _webOptions();
    final AuthorizationCredentialAppleID credential;
    try {
      // 姓名与邮箱必须显式请求；用户可拒绝单项授权。
      credential = await SignInWithApple.getAppleIDCredential(
        webAuthenticationOptions: options,
        scopes: [
          AppleIDAuthorizationScopes.fullName,
          AppleIDAuthorizationScopes.email,
        ],
      );
    } on SignInWithAppleAuthorizationException catch (error) {
      if (error.code == AuthorizationErrorCode.canceled) {
        throw const DwySignInException('user_canceled', '已取消登录');
      }
      throw DwySignInException('provider_error', error.message);
    } on SignInWithAppleNotSupportedException {
      throw const DwySignInException('unavailable', '当前设备不支持 Apple 登录');
    } on Exception {
      // 插件解析未知凭据时也会抛普通 Exception，不透传原始授权响应。
      throw const DwySignInException('provider_error', 'Apple 授权失败');
    }
    final token = credential.identityToken;
    if (token == null || token.isEmpty) {
      throw const DwySignInException('provider_error', 'Apple 未返回身份凭据');
    }
    return DwySocialIdentity(
      provider: provider,
      identityToken: token,
      // 授权码交后端用于撤销授权；撤销入口是 App Store 审核硬性要求。
      authorizationCode: credential.authorizationCode,
      userHint: credential.userIdentifier,
      displayName: joinDisplayName(credential.givenName, credential.familyName),
      email: credential.email,
    );
  }

  @override
  Future<void> signOut() async {
    // Apple 登录没有客户端「登出」；撤销授权须由后端凭授权码调用 Apple
    // revocation 接口，客户端侧无事可做。
  }
}

/// 合并姓名为单个显示名；两段任一为空时跳过，全空返回 null。
String? joinDisplayName(String? givenName, String? familyName) {
  final parts = [
    givenName,
    familyName,
  ].nonNulls.where((part) => part.isNotEmpty).toList();
  return parts.isEmpty ? null : parts.join(' ');
}
