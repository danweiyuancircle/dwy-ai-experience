#if os(iOS)
import SwiftUI
import EIosKit

/// 单页设置由外层宿主负责滚动。示例状态仅用于预览，不修改系统或应用偏好。
struct SettingsGroupExample: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.locale) private var locale
    @State private var appearance = 0
    @State private var language = 0
    @State private var showDeviceName = true
    @State private var destination = 0
    @State private var confirmTransfer = true
    @State private var retention = 30
    @State private var notifyOnCompletion = true
    @State private var sound = false

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.section) {
            VStack(alignment: .leading, spacing: theme.spacing.controlGroup) {
                text("General", "通用").font(theme.typography.sectionTitle).accessibilityAddTraits(.isHeader)
                ESettingsGroup {
                    ESettingsRow.picker(text("Appearance", "外观"), systemImage: "sun", selection: $appearance, options: [
                        EDropdownOption(0, text("System", "跟随系统")),
                        EDropdownOption(1, text("Light", "浅色")),
                        EDropdownOption(2, text("Dark", "深色")),
                    ])
                    ESettingsRow.picker(text("Language", "语言"), systemImage: "globe", selection: $language, options: [
                        EDropdownOption(0, Text(verbatim: "简体中文")),
                        EDropdownOption(1, Text(verbatim: "English")),
                        EDropdownOption(2, text("System", "跟随系统")),
                    ])
                    ESettingsRow.toggle(text("Show device name", "显示设备名称"), systemImage: "monitor", isOn: $showDeviceName)
                }
            }
            VStack(alignment: .leading, spacing: theme.spacing.controlGroup) {
                text("File transfers", "文件传输").font(theme.typography.sectionTitle).accessibilityAddTraits(.isHeader)
                ESettingsGroup {
                    ESettingsRow.picker(text("Save to", "保存位置"), systemImage: "folder", selection: $destination, options: [
                        EDropdownOption(0, text("Downloads", "下载")),
                        EDropdownOption(1, text("Documents", "文稿")),
                        EDropdownOption(2, text("Always ask", "每次询问")),
                    ])
                    ESettingsRow.toggle(text("Confirm before receiving", "接收前确认"), systemImage: "shield", isOn: $confirmTransfer)
                    ESettingsRow.picker(text("Keep history", "保留记录"), systemImage: "history", selection: $retention, options: [
                        EDropdownOption(30, text("30 days", "30 天")),
                        EDropdownOption(7, text("7 days", "7 天")),
                        EDropdownOption(0, text("Off", "不保留")),
                    ])
                }
            }
            VStack(alignment: .leading, spacing: theme.spacing.controlGroup) {
                text("Notifications", "通知").font(theme.typography.sectionTitle).accessibilityAddTraits(.isHeader)
                ESettingsGroup {
                    ESettingsRow.toggle(text("Transfer complete", "传输完成提醒"), systemImage: "bell", isOn: $notifyOnCompletion)
                    ESettingsRow.toggle(text("Play sound", "提示音"), systemImage: "volume-2", isOn: $sound)
                }
            }
        }
    }

    private func text(_ english: String, _ chinese: String) -> Text {
        Text(verbatim: locale.language.languageCode?.identifier == "zh" ? chinese : english)
    }
}
#endif
