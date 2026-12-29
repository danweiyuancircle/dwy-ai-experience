# dwy_image

独立图片包。通过 Flutter ImageProvider 和 flutter_cache_manager 加载网络图片，沿用 liquid_glass_widgets 的进度与重试控件。宿主在应用根节点安装玻璃主题。局部外观可用 placeholderBuilder 和 errorBuilder 自定义。

移动端基线 Android 10 和 iOS 18。Web 不支持本地文件，跨域网络图片需要正确配置 CORS，不承诺持久磁盘缓存。

## 使用


```dart
import 'package:dwy_image/dwy_image.dart';

final images = EImageCache(namespace: 'example_product_account_42');
final source = EImageSource.network(
  Uri.parse('https://images.example.com/avatar.png'),
  cache: images,
  headers: const {'Authorization': 'Bearer TOKEN_FROM_SESSION'},
);

final avatar = EImage(
  source: source,
  width: 64,
  height: 64,
  semanticLabel: '用户头像',
  loadingLabel: '正在加载头像',
  errorLabel: '头像暂不可用',
  retryLabel: '重试',
);
```

本地来源：`EImageSource.asset(name)`、`EImageSource.file(path)`、`EImageSource.memory(bytes)`。内存缓冲区在使用期间不得修改；临时文件必须保留到图片解码完成。

Widget 强制提供逻辑尺寸，加载/失败时布局不改变；按设备像素比生成解码上限，保持原始宽高比。`cacheWidth` / `cacheHeight` 是可选的物理像素上限，不是下载时压缩。没有创建额外的磁盘缩略版本，避免失效时残留未撤销的副本。

- `source.provider(cacheWidth: ..., cacheHeight: ...)`：接入头像、背景和 Flutter 其他组合控件。
- `await source.prefetch(context)`：预加载/解码；失败会返回给调用方，不吞掉错误。
- `await source.invalidate()`：网络图片移除本 scope 的原文件和已登记的所有解码尺寸。本地图片覆盖同一个 source 登记的尺寸。
- `await images.clear()`：只清当前命名空间的磁盘和已登记内存缓存。
- `await images.dispose()`：拒绝新读、等待正在进行的缓存流、关闭元数据仓库；不自动删除磁盘缓存。

默认错误 UI 提供可操作的重试按钮，不显示可能带 URI/认证信息的原始异常。`placeholderBuilder` 和 `errorBuilder` 允许应用覆盖；应用负责其文案和展示策略。减少动态效果开启时不播放淡入。

## 缓存所有权与隐私

网络图片实际加载后才登记内存索引。Flutter 释放最后一个解码尺寸的图片流后，缓存会移除该地址的索引。磁盘文件仍按原策略保留，退出账号时仍需主动清理。

1. 每个产品/账户使用独立、稳定、非秘密的 namespace。只允许字母、数字、下划线、连字符，长度 1–80；同一 isolate 只允许一个存活实例持有同名空间。
2. 不使用 Token 作为 namespace，不记录 Authorization。URL 应优先不携带凭据；上游 Flutter/Provider 的调试诊断可能包含原 URL，因此不要把原始异常/Provider 输出直接提交日志或用户界面。
3. 同一 URL 在不同 namespace 下具有不同内存缓存键。认证头自身不构成身份；切换用户或权限上下文时必须切换 namespace，不能复用同一个账户缓存。
4. 缓存不是加密存储。敏感内容是否允许落盘由应用决定；不适合落盘的私有图片不要走本缓存入口。
5. 注销时先移除消费者，并等待应用的预加载操作，再依次 `await images.clear()`、`await images.dispose()`。禁止在仍展示私有图片的页面上宣称已完成清理。
6. 清理会等待已开始的缓存流，以免后台下载在清空后重新落盘。上游缓存管理器没有公开的通用 HTTP 取消接口；网络响应迟迟不结束时清理会等待，不能把“发起清理”当作已经完成。
7. `custom` 构造器允许高级宿主/测试注入缓存仓库、文件系统和 FileService；这些必须属于本 namespace。`manager` 是高级缓存适配入口，不应从业务页面直接调用或另起未被管理的下载。
