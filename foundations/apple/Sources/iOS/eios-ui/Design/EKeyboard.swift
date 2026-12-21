#if os(iOS)
import SwiftUI
import UIKit

/// 向 UIKit 请求键盘输入焦点。软件键盘是否显示由系统及当前键盘连接状态决定。
@MainActor public enum EKeyboard {
    /// 目标需位于当前场景的 key window。返回值表示输入焦点是否已取得。
    @discardableResult
    public static func request(for input: UIView & UIKeyInput) -> Bool {
        guard input.window?.isKeyWindow == true else { return false }
        if input.isFirstResponder {
            input.reloadInputViews()
            return true
        }
        return input.becomeFirstResponder()
    }

    /// 结束指定输入视图的焦点，避免收起其他页面或视图的键盘。
    @discardableResult
    public static func dismiss(for input: UIView & UIKeyInput) -> Bool {
        input.isFirstResponder && input.resignFirstResponder()
    }
}

/// 可放进工具栏的唤起键盘按钮，调用方提供当前 UIKit 输入或 SwiftUI 焦点绑定。
public struct EKeyboardButton: View {
    private let title: Text
    private let request: () -> Void

    public init(_ title: Text, input: @escaping () -> (UIView & UIKeyInput)?) {
        self.title = title
        request = {
            if let input = input() { EKeyboard.request(for: input) }
        }
    }

    public init(_ title: Text, focus: FocusState<Bool>.Binding) {
        self.title = title
        request = { focus.wrappedValue = true }
    }

    public var body: some View {
        Button(action: request) {
            Label { title } icon: { Image(systemName: "keyboard") }
        }
        .labelStyle(.iconOnly)
    }
}
#endif
