import SwiftUI

/// 普通操作默认 plain。表单主、次操作显式传 primary 或 secondary，危险操作另传 ButtonRole。
public enum EButtonEmphasis: Sendable {
    case primary
    case secondary
    case plain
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
