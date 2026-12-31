# macOS 文件浏览器

`EMacKit` 从 5.4.0 起提供独立的 SwiftUI 文件浏览场景 `EFileBrowser`，最低 macOS 26。

## 接入

宿主持有一个稳定的 `EFileBrowserProvider` 实例。以下示例只提供目录读取，未实现的操作不会显示。对接真实数据时将 `list` 换为当前会话的异步查询。

```swift
import EMacKit
import SwiftUI

@MainActor
final class ReadOnlyFiles: EFileBrowserProvider {
    func list(_ directory: String) async throws -> [EFileItem] {
        switch directory {
        case "/": return [EFileItem(name: "Download", isDirectory: true)]
        case "/Download": return [EFileItem(name: "Notes.txt", isDirectory: false, size: 128)]
        default: throw CocoaError(.fileNoSuchFile)
        }
    }
}

struct FilesPage: View {
    @State private var files = ReadOnlyFiles()

    var body: some View {
        EFileBrowser(provider: files, initialPath: "/",
                     shortcuts: [("下载", "/Download")])
            .frame(minWidth: 600, minHeight: 400)
    }
}
```

- 路径以 `/` 开头。每项只提供名称，同一目录中名称唯一。大小单位为字节，缺失大小和时间时传 `nil`。目录读取出错时抛错，组件保留上一个成功目录。
- 双击或按回车进入目录或请求预览。工具栏支持手动路径、搜索、排序、刷新和更多操作。按住 Command 或 Shift 多选，右键命令面向当前有效选择。搜索隐藏的项目会移出选择。同目录刷新保留滚动位置，进入其他目录清空搜索与选择。
- `more` 与 `status` 均接收当前目录和选中项，分别扩展工具栏菜单和底栏右侧操作。`contextMenu` 每次提供新的原生菜单项，调用方持有菜单项的 target。
- 对端只提供授权清单时，传 `flatListTitle` 收起导航。需要限定批量条数时用 `selectionLimit`。业务层仍要检查数量和标识。宿主可用 `onRefresh` 接管用户刷新，等收到新快照后再调用 `EFileBrowserControl.reload()`。同名项目实际身份变更时调用 `clearSelection()`。
- 宿主自行路由快捷键时传 `shortcutsEnabled: false`，在有效前台窗口调用控制器的 `reload()` 或 `goToFolder()`。使用 `opensOnSingleClick` 指定单击打开的项目，按住修饰键仍为选择。文件未提供预览但允许下载时打开下载面板。无时区时间原文可用 `modifiedText`，排序使用 `modified`。

## 注入文件操作

在 Provider 的 `capabilities` 中构造 `EFileCapabilities`，只给已实现的操作设置闭包。使用计算属性，避免实例通过存储闭包强持有自己。

| 闭包 | 参数及约束 |
| --- | --- |
| `createFile`、`createFolder` | 接收新项目完整绝对路径。组件先校验名称和列表中的同名项 |
| `rename`、`move`、`copy` | 接收源路径、目标完整路径。重命名只编辑末段，移动和复制输入包含文件名的完整路径 |
| `delete` | 组件在展示选中路径并确认后逐项提交。宿主决定是否允许递归删除 |
| `preview` | 文件绝对路径。宿主管理预览内容、临时文件和展示周期 |
| `upload` | 本地 URL、远端目标完整路径、进度回调。默认只允许普通文件，显式设置 `uploadFolders` 开启目录 |
| `download` | 远端源路径、本地目标 URL、进度回调。单文件另存为，多项选择目标文件夹。开启 `downloadFolders` 前应实现目录递归下载 |

闭包在主线程发起。文件读写和网络传输应在异步服务中执行，回到主线程报告 0 到 1 的进度，交付完成后才返回。宿主负责权限、路径范围、符号链接、同名冲突、原子交付和失败清理。不能依赖界面校验作为写入保障。用户选择的 URL 在操作执行期间由组件持有访问范围，跨会话恢复需宿主另行管理。

`availability(_:in:selection:)` 可按目录和选中项返回可用、隐藏、禁用及原因、锁定及解锁动作。状态查询不得弹窗。锁定项只触发解锁流程。切换设备或账号时替换 Provider，旧会话必须拒绝失效操作。Finder 可能在窗口关闭后请求兑现下载，使用开始拖动时的原始路径和会话，重新验证权限。

需要解锁后续办时，使用 `requiresAuthorization`。宿主核实仍是当前会话后调用传入的续办动作。组件再次校验当前目录、选择和权限，只续办一次。写入确认和 Finder 拖出不会自动重放。Finder 需要独立的落盘策略时设置 `promiseDownload`，否则沿用 `download`。

批量操作串行执行。抛出 `EFileTransferSkipped()` 表示跳过当前项。单项失败会汇总，`CancellationError`、`CocoaError.userCancelled` 或撤权会停止后续项目。部分成功后仍刷新目录。`didFinish` 提供成功、跳过、失败和未完成数量。传输引擎应响应任务取消。

## 本地示例

在已选择完整 Xcode 的环境中，从仓库根运行 `xcrun swift run --disable-automatic-resolution MacBusinessGallery --files`，或从 MacBusinessGallery 主窗口点「打开文件浏览器」。示例在独立临时目录内提供可写文件、Quick Look 和双向普通文件传输。正常退出会清除临时目录，用户另存的文件保留。

完整实现见 `foundations/apple/packages/macOS/eplayground/Hosts/MacBusiness/Sources/MacBusinessGallery/GalleryFiles.swift`。
