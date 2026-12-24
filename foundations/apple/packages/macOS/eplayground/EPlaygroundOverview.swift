#if os(macOS)
import SwiftUI
import EMacKit

/// 直接复用目录示例，新增基础控件时自动收录。独立业务面板留在业务目录。
struct EPlaygroundOverview: View {
    @Environment(\.eControlTheme) private var theme
    let options: EPreviewOptions
    let open: (EPlaygroundComponent) -> Void
    @State private var columns = 1

    static let controls = EPlaygroundComponent.catalogComponents.filter {
        $0 != .tabBar && EPlaygroundSelection.component($0).menu == .basic
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Component overview", bundle: .module).font(.title2.bold())
                    Spacer()
                    Text("Preview only · No device changes", bundle: .module).foregroundStyle(theme.colors.secondaryText)
                }
                EPreviewArea(options: options) {
                    VStack(alignment: .leading, spacing: 14) {
                        heading(.tabBar)
                        TabBarExample(bundle: .module)
                        Divider()
                        DeviceSettingsSample()
                    }
                }
                Text("All controls", bundle: .module).font(.title3.bold()).padding(.top, 6)
                // 各示例高度差异大，独立滚动布局列避免短示例为同排长表单留白。
                HStack(alignment: .top, spacing: 16) {
                    ForEach(0..<columns, id: \.self) { column in
                        LazyVStack(alignment: .leading, spacing: 18) {
                            ForEach(Self.column(column, count: columns)) { component in
                                VStack(alignment: .leading, spacing: 8) {
                                    heading(component)
                                    EPreviewArea(options: options) {
                                        EPlaygroundFixture(component: component)
                                    }
                                }
                            }
                        }
                        .frame(minWidth: 0, maxWidth: .infinity)
                    }
                }
            }
            .padding(20)
        }
        .onGeometryChange(for: Int.self) { geometry in
            max(1, min(3, Int((geometry.size.width - 24) / 396)))
        } action: { columns = $0 }
        .accessibilityIdentifier("playground.overview.page")
    }

    static func column(_ index: Int, count: Int) -> [EPlaygroundComponent] {
        stride(from: index, to: controls.count, by: count).map { controls[$0] }
    }

    private func heading(_ component: EPlaygroundComponent) -> some View {
        HStack {
            Text(verbatim: component.symbol).font(.headline)
            Spacer()
            Button { open(component) } label: {
                HStack(spacing: 4) {
                    Text("Open example", bundle: .module)
                    Image(lucide: "chevron-right").font(.caption)
                }
            }.buttonStyle(.link)
        }
    }
}

private struct DeviceSettingsSample: View {
    @Environment(\.eControlTheme) private var theme
    @State private var address = "192.168.1.128"
    @State private var reconnect = true
    @State private var notify = false
    @State private var lastAction: LocalizedStringKey?

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 18) {
                summary.frame(minWidth: 330)
                settings.frame(minWidth: 320)
            }
            VStack(spacing: 16) { summary; settings }
        }
    }

    private var summary: some View {
        VStack(spacing: 14) {
            ECard {
                HStack(spacing: 10) {
                    Image(lucide: "monitor").font(.title2).foregroundStyle(theme.accent)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: "MagicBox_M22").font(.headline)
                        Text(verbatim: "Android 9").font(.caption).foregroundStyle(theme.colors.secondaryText)
                    }
                    Spacer()
                    Circle().fill(theme.colors.success).frame(width: 7, height: 7)
                    Text("Online", bundle: .module).font(.caption)
                }
            }
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    action("Save", "check", primary: true)
                    action("Test connection", "refresh-cw")
                }
                HStack(spacing: 8) {
                    action("Disconnect", "power")
                    action("Remove device", "trash", role: .destructive)
                }
            }
            if let lastAction {
                Label { Text(lastAction, bundle: .module) } icon: { Image(lucide: "circle-check") }
                    .font(.caption).foregroundStyle(theme.colors.secondaryText)
            }
        }
    }

    private var settings: some View {
        VStack(spacing: 0) {
            ESettingsRow(Text("Device address", bundle: .module), systemImage: "network") {
                EInputView(Text("Device address", bundle: .module), text: $address, showsClearButton: false)
                    .frame(width: 138)
            }.frame(minHeight: 48)
            Divider().padding(.leading, 26)
            ESettingsRow(Text("Reconnect automatically", bundle: .module), systemImage: "refresh-cw", isOn: $reconnect)
                .frame(minHeight: 48)
            Divider().padding(.leading, 26)
            ESettingsRow(Text("Notify on disconnect", bundle: .module), systemImage: "bell", isOn: $notify)
                .frame(minHeight: 48)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, theme.spacing.cardInset)
        .background(theme.colors.surface, in: RoundedRectangle(cornerRadius: theme.cardRadius))
    }

    private func action(_ title: LocalizedStringKey, _ symbol: String,
                        primary: Bool = false, role: ButtonRole? = nil) -> some View {
        EButton(emphasis: primary ? .primary : .secondary, role: role, action: { lastAction = title }) {
            HStack(spacing: 6) {
                Image(lucide: symbol)
                Text(title, bundle: .module)
            }.frame(maxWidth: .infinity)
        }
    }
}
#endif
