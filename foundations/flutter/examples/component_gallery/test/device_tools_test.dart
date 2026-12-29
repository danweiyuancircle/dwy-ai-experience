import 'package:dwy_media/dwy_media.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_playground/device_tools.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:permission_handler_platform_interface/permission_handler_platform_interface.dart';

class _Storage extends TestFlutterSecureStoragePlatform {
  _Storage() : super({'existing': 'preserve'});

  final keys = <String>{};
  bool fail = false;

  @override
  Future<String?> read({
    required String key,
    required Map<String, String> options,
  }) async {
    keys.add(key);
    if (fail) throw PlatformException(code: 'locked');
    return super.read(key: key, options: options);
  }
}

class _Permissions extends PermissionHandlerPlatform {
  PermissionStatus status = PermissionStatus.denied;

  @override
  Future<PermissionStatus> checkPermissionStatus(Permission permission) async {
    expect(permission, Permission.camera);
    return status;
  }
}

class _Picker extends ImagePickerPlatform {
  XFile? selected;
  LostDataResponse lost = LostDataResponse.empty();

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    expect(source, ImageSource.gallery);
    expect(options.requestFullMetadata, isFalse);
    return selected;
  }

  @override
  Future<LostDataResponse> getLostData() async => lost;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'secure storage cleans only its own key even after read failure',
    () async {
      final previous = FlutterSecureStoragePlatform.instance;
      addTearDown(() => FlutterSecureStoragePlatform.instance = previous);
      final storage = _Storage();
      FlutterSecureStoragePlatform.instance = storage;
      expect(await checkSecureStorage(), '读写成功，测试数据已删除');
      storage.fail = true;
      await expectLater(
        checkSecureStorage(),
        throwsA(isA<PlatformException>()),
      );
      expect(storage.keys, hasLength(2));
      expect(storage.data, {'existing': 'preserve'});
    },
  );

  test('camera status is read again without requesting permission', () async {
    final previous = PermissionHandlerPlatform.instance;
    addTearDown(() => PermissionHandlerPlatform.instance = previous);
    final permissions = _Permissions();
    PermissionHandlerPlatform.instance = permissions;
    expect(await checkPermission(), '相机未授权');
    permissions.status = PermissionStatus.granted;
    expect(await checkPermission(), '相机已授权');
  });

  test('image selection and Android recovery only show byte counts', () async {
    final previous = ImagePickerPlatform.instance;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() {
      ImagePickerPlatform.instance = previous;
      debugDefaultTargetPlatformOverride = null;
    });
    final picker = _Picker();
    ImagePickerPlatform.instance = picker;
    expect(await recoverImage(), isNull);
    expect(await pickImage(), '已取消选择');
    final file = XFile.fromData(Uint8List(48), name: 'private.jpg');
    picker.selected = file;
    expect(await pickImage(), '已选择图片，48 字节');
    picker.lost = LostDataResponse(files: [file]);
    expect(await recoverImage(), '已恢复图片，48 字节');
    picker.lost = LostDataResponse(exception: PlatformException(code: 'lost'));
    await expectLater(recoverImage(), throwsA(isA<DwyMediaException>()));
  });
}
