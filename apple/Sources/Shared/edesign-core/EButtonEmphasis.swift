import SwiftUI

/// macOS 默认 secondary，iOS 默认 plain。主操作显式传 primary，危险操作另传 ButtonRole。
public enum EButtonEmphasis: Sendable {
    case primary
    case secondary
    #if !os(macOS)
    case plain
    #endif
}

extension EnvironmentValues {
    @Entry package var eActionIsSelected = false
}

public extension View {
    /// 仅用于有持续选中状态的普通操作，直接挂在单个按钮上。状态由调用方持有。
    func eActionSelected(_ selected: Bool) -> some View {
        environment(\.eActionIsSelected, selected)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
