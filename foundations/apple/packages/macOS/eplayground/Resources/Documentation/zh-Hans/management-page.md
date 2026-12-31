# EManagementPage

ID: designkit.mac.management-page
Module: EMacKit
Platform: macOS 26.0+
Package: 5.2.0

## 用途
浏览设备、应用或模板，统一标题、搜索和筛选布局。

## 能力
- 工具区 — tools 是可选插槽。ESearchField 放首位吸收余宽，后面可平铺分段筛选、菜单和多个按钮。筛选按标签等宽，空间不足时工具自动换行。只需操作时可省略搜索，控件按内容宽度排列。
- 内容区 — 设备用 ECardGrid(.summary)，应用用 ECardGrid(.tile)，常驻开关用 ESettingsGroup。
- 操作区 — 新增入口放页头，单项次操作放在 ECardItem 的 actions 内。

## 参数、状态与约束
复制示例后，用 ManagementPageExample(scene: .apps) 查看应用管理，.devices、.materials、.templates 分别展示设备、素材和文件模板。宿主管理查询、选中项和稳定 ID。不要再套滚动容器。无匹配项时用行内 EStateView，保留筛选入口。操作仅修改示例状态。
