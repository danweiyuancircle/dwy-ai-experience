#if os(iOS)
import SwiftUI

/// 用于 SwiftUI `swipeActions` 的原生动作。危险角色和状态色优先于列表的品牌强调色。
public struct ESwipeAction<Label: View>: View {
    @Environment(\.self) private var environment
    private let role: ButtonRole?
    private let tone: EStatusTone?
    private let action: () -> Void
    private let label: Label

    public init(role: ButtonRole? = nil, tone: EStatusTone? = nil,
                action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.role = role
        self.tone = tone
        self.action = action
        self.label = label()
    }

    @ViewBuilder public var body: some View {
        let button = Button(role: role, action: action) { label }
        if let tint = tint(in: environment) {
            button.tint(tint)
        } else {
            button
        }
    }

    func tint(in environment: EnvironmentValues) -> Color? {
        if role == .destructive { return environment.eControlTheme.colors.danger }
        return tone?.color(in: environment)
    }
}
#endif
