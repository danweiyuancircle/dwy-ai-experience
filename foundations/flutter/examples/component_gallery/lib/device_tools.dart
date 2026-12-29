import 'dart:convert';
import 'dart:math';

import 'package:dwy_media/dwy_media.dart';
import 'package:dwy_permission/dwy_permission.dart';
import 'package:dwy_secure_storage/dwy_secure_storage.dart';

/// 每次使用独立的临时账号，读写或清理失败时由页面提示。
Future<String> checkSecureStorage() async {
  final random = Random.secure();
  final storage = ESecureStorage(
    product: 'glass_playground',
    account: base64Url.encode(List.generate(16, (_) => random.nextInt(256))),
  );
  const key = 'probe';
  const value = 'playground';
  await storage.write(key, value);
  try {
    if (await storage.read(key) != value) {
      throw StateError('安全存储读回的内容不一致');
    }
  } finally {
    await storage.remove(key);
  }
  return '读写成功，测试数据已删除';
}

/// 只读本次相机授权状态，不触发授权框或打开相机。
Future<String> checkPermission() async {
  final status = await EPermissions().status(DwyPermissionKind.camera);
  return switch (status) {
    DwyPermissionStatus.granted => '相机已授权',
    DwyPermissionStatus.denied => '相机未授权',
    DwyPermissionStatus.permanentlyDenied => '相机未授权，可在设置中开启',
    DwyPermissionStatus.restricted => '系统限制了相机访问',
    DwyPermissionStatus.limited => '相机访问权限有限',
    DwyPermissionStatus.provisional => '相机已临时授权',
  };
}

/// 仅返回文件大小。选择器可能返回原图路径，不能在此删除文件。
Future<String> pickImage() async {
  final files = await ESystemMediaPicker().pickImages();
  if (files.isEmpty) return '已取消选择';
  return '已选择图片，${await files.single.length()} 字节';
}

/// Android 启动后、发起新选择前调用一次。没有待恢复结果时返回 null。
Future<String?> recoverImage() async {
  final files = await ESystemMediaPicker().recoverLostData();
  if (files.isEmpty) return null;
  return '已恢复图片，${await files.single.length()} 字节';
}
