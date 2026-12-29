import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:dwy_database/dwy_database.dart';
import 'package:dwy_log/dwy_log.dart';
import 'package:dwy_network/dwy_network.dart';

/// 仅在本机回环地址发送请求，核对损坏的 JSON 不会掩盖 HTTP 错误。
Future<String> checkNetwork() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  try {
    final client = EHttpClient(
      DwyHttpConfig(baseUrl: Uri.parse('http://127.0.0.1:${server.port}/')),
    );
    try {
      await Future.wait<void>([
        server.asyncMap<void>((request) async {
          final response = request.response;
          response.statusCode = HttpStatus.serviceUnavailable;
          response.headers.contentType = ContentType.json;
          response.write('{');
          await response.close();
        }).first,
        // 桌面环境可能设置了未排除回环地址的 HTTP 代理。
        HttpOverrides.runZoned(
          () => _verifyHttpFailure(client),
          findProxyFromEnvironment: (_, _) => 'DIRECT',
        ),
      ], eagerError: true);
      return 'JSON 损坏时仍收到 HTTP 503';
    } finally {
      await client.close();
    }
  } finally {
    await server.close(force: true);
  }
}

Future<void> _verifyHttpFailure(EHttpClient client) async {
  try {
    await client.request<Object?>('/', decode: (value) => value);
  } on DwyNetworkException catch (error) {
    if (error.kind != DwyNetworkErrorKind.response ||
        error.statusCode != HttpStatus.serviceUnavailable ||
        error.responseData != null) {
      rethrow;
    }
    return;
  }
  throw StateError('未识别 HTTP 503 错误');
}

/// 在独立临时目录写入示例字段，关闭日志后检查落盘内容。
Future<String> checkLog() => _withDirectory((directory) async {
  const marker = 'playground-sample';
  final logger = await ELogger.open(DwyLogConfig(directory: directory));
  try {
    await logger.info('示例日志', fields: {'token': marker});
  } finally {
    await logger.close();
  }
  final text = await File('${directory.path}/latest.log').readAsString();
  final record = jsonDecode(text) as Map<String, Object?>;
  final fields = record['fields'] as Map<String, Object?>;
  if (fields['token'] != '[REDACTED]' || text.contains(marker)) {
    throw StateError('日志字段未脱敏');
  }
  return '日志回读确认，敏感字段已替换为 [REDACTED]';
});

/// 每次新建 SQLite 文件，核对写入内容，关闭连接后清理临时目录。
Future<String> checkDatabase() => _withDirectory((directory) async {
  final handle = await EDatabase.open(
    file: File('${directory.path}/sample.sqlite'),
    create: _SampleDatabase.new,
  );
  try {
    final db = handle.database;
    await db.customStatement('CREATE TABLE notes (body TEXT NOT NULL)');
    const message = '示例记录';
    await db.customStatement('INSERT INTO notes VALUES (?)', [message]);
    final row = await db.customSelect('SELECT body FROM notes').getSingle();
    if (row.read<String>('body') != message) {
      throw StateError('数据库读写结果不一致');
    }
    return '已写入并读回 1 条记录';
  } finally {
    await handle.close();
  }
});

Future<String> _withDirectory(Future<String> Function(Directory) check) async {
  final directory = await Directory.systemTemp.createTemp('dwy-playground-');
  try {
    return await check(directory);
  } finally {
    await directory.delete(recursive: true);
  }
}

class _SampleDatabase extends GeneratedDatabase {
  _SampleDatabase(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];
}
