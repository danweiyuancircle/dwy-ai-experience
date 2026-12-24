# EDropdown

ID: designkit.mac.menu
Module: EMacKit
Platform: macOS 26.0+
Package: 4.1.0

## 用途
下拉单选、多选和操作菜单统一用 EDropdown。

## 能力
- 单选 — 绑定单值并传入 EDropdownOption 列表。示例提供空值和可动态移除的候选。
- 多选 — 绑定 Set，再次选择同一项可取消。
- 命令 — 用 EAction、分组和嵌套 EDropdown 组合多级操作。依次打开混合菜单、更多操作和外观。
- 分离按钮 — primaryAction 执行主操作，点击箭头打开其他命令。
- 图标 — systemImage 接受 Lucide 图标名。纯图标触发器要提供辅助功能标签。

## 参数、状态与约束
选项值必须唯一。候选被移除时绑定值保持不变。示例只用本地状态，跨启动记忆需绑定持久化状态。取消菜单不执行操作。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。
