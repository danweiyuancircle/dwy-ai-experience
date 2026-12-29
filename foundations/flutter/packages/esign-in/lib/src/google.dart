import 'package:google_sign_in/google_sign_in.dart';

import 'adapters.dart';
import 'models.dart';

/// 基于 Flutter 官方 `google_sign_in` 7.x 的 Google 登录实现。
///
/// 宿主通过平台配置文件提供客户端标识，初始化由本适配器统一管理。
class EGoogleSignInProvider implements DwySignInAdapter {
  EGoogleSignInProvider({GoogleSignIn? signIn})
    : _signIn = signIn ?? GoogleSignIn.instance;

  final GoogleSignIn _signIn;
  // SDK 要求每个实例只初始化一次，多个适配器和并发调用共享进行中的任务。
  static final _initializations = Expando<Future<void>>();

  @override
  String get provider => 'google';

  Future<void> _initialize() async {
    try {
      await _signIn.initialize();
    } catch (_) {
      _initializations[_signIn] = null;
      rethrow;
    }
  }

  Future<T> _run<T>(Future<T> Function() action) async {
    try {
      await (_initializations[_signIn] ??= _initialize());
      return await action();
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        throw const DwySignInException('user_canceled', '已取消登录');
      }
      throw DwySignInException(
        'provider_error',
        error.description ?? 'Google 授权失败',
      );
    } on Exception {
      throw const DwySignInException('provider_error', 'Google 授权失败');
    }
  }

  @override
  Future<DwySocialIdentity> signIn() async {
    final account = await _run(_signIn.authenticate);
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const DwySignInException('provider_error', 'Google 未返回身份凭据');
    }
    return DwySocialIdentity(
      provider: provider,
      identityToken: idToken,
      userHint: account.id,
      displayName: account.displayName,
      // email 恒为非空串；用户可能授权受限账号，空串按无邮箱处理。
      email: account.email.isEmpty ? null : account.email,
    );
  }

  @override
  Future<void> signOut() => _run(_signIn.signOut);
}
