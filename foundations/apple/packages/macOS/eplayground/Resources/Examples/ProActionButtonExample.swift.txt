#if os(macOS)
import SwiftUI
import EMacKit

/// 两组只展示锁标与交互，实际操作前由宿主检查权益。
struct ProActionButtonExample: View {
    var bundle: Bundle = .main
    var isBusy = false
    @State private var count = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Action count: \(count)", bundle: bundle)
            preview(locked: true)
            Divider()
            preview(locked: false)
        }
    }

    private func preview(locked: Bool) -> some View {
        let hint = Text("Requires Pro", bundle: bundle)
        return VStack(alignment: .leading, spacing: 12) {
            (locked ? Text("Locked", bundle: bundle) : Text("Unlocked", bundle: bundle)).font(.headline)
            HStack(spacing: 16) {
                EButton(Text("Favorite", bundle: bundle), iconOnly: true, action: record) { EIcon("star") }
                    .eProLock(locked, placement: .icon, hint: hint)
                EButton(emphasis: .secondary, action: record) {
                    VStack {
                        EIcon("folder")
                        Text("Downloads", bundle: bundle)
                    }
                    .padding(12)
                    .eProLock(locked, placement: .tile, hint: hint)
                }
                EDropdown(Text("Actions", bundle: bundle)) {
                    EAction(Text("Save", bundle: bundle), systemImage: "check", lockedHint: locked ? hint : nil, action: record)
                }
            }
            EButton(emphasis: .secondary, action: record) {
                Text("Edit name", bundle: bundle).eProLock(locked, placement: .row, hint: hint)
            }
            EButton(emphasis: .secondary, action: record) {
                Text("Secondary action", bundle: bundle).eProLock(locked, placement: .inline, hint: hint)
            }
            EButton(emphasis: .primary, action: record) {
                Text("Primary action", bundle: bundle).eProLock(locked, placement: .primary, hint: hint)
            }
            EProActionButton(Text("Save", bundle: bundle), isLocked: locked, lockedHint: hint,
                             isBusy: isBusy, action: record)
        }
    }

    private func record() { count += 1 }
}
#endif
