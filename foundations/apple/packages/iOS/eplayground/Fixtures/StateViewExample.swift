#if os(iOS)
import SwiftUI
import EIosKit

/// 内容状态必须由业务显式提供，组件不会从数据推断成功。
struct StateViewExample: View {
    @State private var state = EContentState.empty

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EDropdown("Content state", selection: $state, options: [
                EDropdownOption(EContentState.idle, Text("Idle")),
                EDropdownOption(EContentState.loading, Text("Loading")),
                EDropdownOption(EContentState.success, Text("Success")),
                EDropdownOption(EContentState.empty, Text("Empty")),
                EDropdownOption(EContentState.failure, Text("Failure")),
            ])
            EStateView(state, title: Text("Explicit content state"), detail: Text("The component never infers success from the data")) {
                EButton("Retry") { state = .loading }
            }
        }
    }
}
#endif
