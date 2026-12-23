#if os(macOS)
import SwiftUI

/// 系统工具栏里的纯图标操作。宿主负责材质、分组与点击区域；title 用于辅助功能和提示。
public struct EToolbarIconItem: ToolbarContent {
    private let title: Text
    private let systemImage: String
    private let placement: ToolbarItemPlacement
    private let isEnabled: Bool
    private let role: ButtonRole?
    private let accessibilityIdentifier: String?
    private let action: () -> Void

    /// 在 .toolbar 中声明；title 由应用本地化，isEnabled 控制包含辅助功能在内的所有操作入口。
    public init(_ title: Text, systemImage: String, placement: ToolbarItemPlacement = .automatic,
                isEnabled: Bool = true, action: @escaping () -> Void) {
        self.init(title, systemImage: systemImage, placement: placement, isEnabled: isEnabled,
                  role: nil, accessibilityIdentifier: nil, action: action)
    }

    private init(_ title: Text, systemImage: String, placement: ToolbarItemPlacement, isEnabled: Bool,
                 role: ButtonRole?, accessibilityIdentifier: String?, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.placement = placement
        self.isEnabled = isEnabled
        self.role = role
        self.accessibilityIdentifier = accessibilityIdentifier
        self.action = action
    }

    /// 原生关闭入口，沿用宿主的强调色。title 是本地化的辅助功能名称。
    public static func close(_ title: Text, placement: ToolbarItemPlacement = .cancellationAction,
                             isEnabled: Bool = true, accessibilityIdentifier: String? = nil,
                             action: @escaping () -> Void) -> Self {
        Self(title, systemImage: "xmark", placement: placement, isEnabled: isEnabled, role: .cancel,
             accessibilityIdentifier: accessibilityIdentifier, action: action)
    }

    public var body: some ToolbarContent {
        ToolbarItem(placement: placement) {
            let button = Button(role: role, action: action) {
                Label { title } icon: { Image(systemName: systemImage) }
            }
            .labelStyle(.iconOnly)
            .help(title)
            .disabled(!isEnabled)
            if let accessibilityIdentifier {
                button.accessibilityIdentifier(accessibilityIdentifier)
            } else {
                button
            }
        }
    }
}
#endif
