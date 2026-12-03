import SwiftUI

/// 系统工具栏里的纯图标操作。宿主负责材质、分组与点击区域；title 用于辅助功能和提示。
public struct EToolbarIconItem: ToolbarContent {
    private let title: Text
    private let systemImage: String
    private let placement: ToolbarItemPlacement
    private let isEnabled: Bool
    private let action: () -> Void

    /// 在 .toolbar 中声明；title 由应用本地化，isEnabled 控制包含辅助功能在内的所有操作入口。
    public init(_ title: Text, systemImage: String, placement: ToolbarItemPlacement = .automatic,
                isEnabled: Bool = true, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.placement = placement
        self.isEnabled = isEnabled
        self.action = action
    }

    public var body: some ToolbarContent {
        ToolbarItem(placement: placement) {
            Button(action: action) {
                Label { title } icon: { Image(systemName: systemImage) }
            }
            .labelStyle(.iconOnly)
            .help(title)
            .disabled(!isEnabled)
        }
    }
}
