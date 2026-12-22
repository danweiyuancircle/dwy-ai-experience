#if os(iOS)
import SwiftUI
import EIosKit

/// 取消请求与真实取消结果分别由业务回写；示例只改本地状态。
struct ProgressExample: View {
    @State private var phase = ETaskPhase.running
    @State private var blocking = false
    @State private var fraction = 0.25

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EProgress(title, progress: fraction, phase: phase, onCancel: { phase = .cancelling })
            Slider(value: $fraction, in: 0...1)
            EButton("Show blocking progress") { blocking = true }
            EButton("Confirm cancellation") { phase = .cancelled }
                .disabled(phase != .cancelling)
            EButton("Restart task") { phase = .running }
            EProgress(Text("Indeterminate task"), phase: .running)
        }
        .eProgress(blocking, title: Text("Preparing"), progress: fraction, onCancel: { blocking = false })
    }

    private var title: Text {
        switch phase {
        case .running: Text("Task is running")
        case .cancelling: Text("Cancellation requested")
        case .cancelled: Text("Task was cancelled")
        case .succeeded: Text("Task succeeded")
        case .failed: Text("Task failed")
        }
    }
}
#endif
