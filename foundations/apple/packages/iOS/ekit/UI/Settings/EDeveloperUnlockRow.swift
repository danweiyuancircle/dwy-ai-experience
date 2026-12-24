#if os(iOS) && DEBUG
import SwiftUI

/// 放在应用的开发者选项中，绑定购买服务的 debugUnlockAll。
public struct EDeveloperUnlockRow: View {
    @Binding private var isOn: Bool

    /// 仅绑定调试开关，不写购买凭证。
    public init(isOn: Binding<Bool>) {
        _isOn = isOn
    }

    public var body: some View {
        ESettingsRow.toggle(Text("Unlock all features", tableName: "Settings", bundle: .module),
                     systemImage: "lock-open",
                     detail: Text("Turn on for lifetime access. Turn off to use actual entitlements.", tableName: "Settings", bundle: .module),
                     isOn: $isOn)
    }
}
#endif
