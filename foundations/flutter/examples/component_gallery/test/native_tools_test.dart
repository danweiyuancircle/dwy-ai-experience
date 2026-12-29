import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:glass_playground/native_tools.dart';

void main() {
  test('loopback preserves HTTP 503 on invalid JSON', () async {
    final result = await HttpOverrides.runZoned(
      checkNetwork,
      findProxyFromEnvironment: (_, _) => fail('回环请求不应使用环境代理'),
    );
    expect(result, contains('HTTP 503'));
  });

  test('log file contains a redacted field', () async {
    expect(await checkLog(), contains('[REDACTED]'));
  });

  test('SQLite checks start with a fresh database', () async {
    expect(await checkDatabase(), contains('1 条'));
    expect(await checkDatabase(), contains('1 条'));
  });
}
