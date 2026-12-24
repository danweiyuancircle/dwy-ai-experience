#if os(macOS)
import SwiftUI

/// 在页面或 sheet 内显示随按钮定位的简短帮助，继承当前宿主的主题与控件位置。
public struct EHelpButton: View {
    @Environment(\.eControlTheme) private var theme
    private let title: LocalizedStringResource
    private let message: LocalizedStringResource

    /// title 同时用于辅助功能名称和悬停提示，message 是点击后显示的帮助正文。
    public init(_ title: LocalizedStringResource, message: LocalizedStringResource) {
        self.title = title
        self.message = message
    }

    public var body: some View {
        EPopover(title, systemImage: "circle-question-mark") { dismiss in
            Text(message)
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(idealWidth: 220, maxWidth: 300, alignment: .leading)
                .padding(theme.spacing.group)
                .onExitCommand(perform: dismiss)
        }
    }
}
#endif
