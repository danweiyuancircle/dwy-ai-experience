import 'package:dwy_sign_in/dwy_sign_in.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

import 'google_test.dart' show FakeGooglePlatform, user;

class _GooglePlatform extends FakeGooglePlatform {
  int attempts = 0;
  bool ready = false;

  @override
  Future<void> init(InitParameters params) async {
    attempts++;
    if (attempts == 1) {
      throw const GoogleSignInException(
        code: GoogleSignInExceptionCode.unknownError,
      );
    }
    if (attempts == 2) throw PlatformException(code: 'channel-error');
    await Future<void>.delayed(Duration.zero);
    ready = true;
  }

  @override
  Future<void> signOut(SignOutParams params) async {
    expect(ready, isTrue);
    await super.signOut(params);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('failed init can retry and callers share one successful init', () async {
    final original = GoogleSignInPlatform.instance;
    addTearDown(() => GoogleSignInPlatform.instance = original);
    final platform = _GooglePlatform()..user = user();
    GoogleSignInPlatform.instance = platform;
    final first = EGoogleSignInProvider();
    final second = EGoogleSignInProvider();
    final failure = throwsA(
      isA<DwySignInException>().having((e) => e.code, 'code', 'provider_error'),
    );
    await expectLater(first.signIn(), failure);
    await expectLater(second.signOut(), failure);
    await (first.signIn(), second.signOut(), first.signIn()).wait;
    await second.signIn();
    expect(platform.attempts, 3);
    expect(platform.signOutCount, 1);
  });
}
