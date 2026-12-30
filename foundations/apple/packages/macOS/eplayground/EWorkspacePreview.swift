#if os(macOS)
import SwiftUI
import EMacKit

/// 设备工作区以本地样例数据演示筛选、选择和检查器。设置入口由所属窗口提供。
public struct EWorkspacePreview: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var devices = Device.samples
    @State private var filter = Filter.all
    @State private var query = ""
    @State private var selection: UUID? = Device.samples.first?.id
    @State private var sortAscending: Bool?
    @State private var sidebarVisible = true
    @State private var adding = false
    @State private var name = ""
    @State private var panel: Panel?
    @State private var capturedAt = Date.now
    private let openSettings: () -> Void

    public init(openSettings: @escaping () -> Void) { self.openSettings = openSettings }

    private enum Filter: String, CaseIterable {
        case all = "All devices", online = "Online devices", offline = "Offline devices"

        var icon: String {
            switch self {
            case .all: "layout-grid"
            case .online: "wifi"
            case .offline: "wifi-off"
            }
        }

        func includes(_ device: Device) -> Bool {
            self == .all || (self == .online) == device.online
        }
    }

    private enum Panel: String, Identifiable {
        case details = "Device details", mirror = "Screen preview", screenshot = "Screenshot preview"
        case apps = "Applications", files = "Files", logs = "Logs"
        var id: Self { self }
    }

    private struct Device: Identifiable {
        let id = UUID()
        let name: String
        let connection: String
        var online: Bool
        let battery: Int
        let used: Int
        var symbol: String { name == "Pixel Tablet" ? "tablet" : "smartphone" }
        static let samples = [
            Device(name: "Pixel 9 Pro", connection: "USB", online: true, battery: 86, used: 68),
            Device(name: "Galaxy S24", connection: "Wi-Fi", online: true, battery: 74, used: 52),
            Device(name: "Xiaomi 14", connection: "USB", online: true, battery: 92, used: 47),
            Device(name: "Pixel Tablet", connection: "USB", online: true, battery: 61, used: 81),
            Device(name: "OnePlus 12", connection: "Wi-Fi", online: false, battery: 56, used: 39),
            Device(name: "OPPO Find X7", connection: "Wi-Fi", online: false, battery: 47, used: 72),
        ]
    }

    private var matches: [Device] {
        let result = devices.filter { filter.includes($0) && (query.isEmpty || $0.name.localizedStandardContains(query)) }
        guard let sortAscending else { return result }
        return result.sorted { $0.name.localizedStandardCompare($1.name) == (sortAscending ? .orderedAscending : .orderedDescending) }
    }

    private var device: Device? { matches.first { $0.id == selection } ?? matches.first }

    public var body: some View {
        GeometryReader { geometry in
            let sidebarFits = geometry.size.width >= 760
            let inspectorFits = geometry.size.width >= 560
            HStack(spacing: 0) {
                if sidebarFits && sidebarVisible {
                    sidebar
                        .frame(minWidth: min(195, geometry.size.width * 0.18))
                        .fixedSize(horizontal: true, vertical: false)
                    Divider()
                }
                VStack(alignment: .leading, spacing: theme.spacing.group) {
                    HStack {
                        if !sidebarFits || !sidebarVisible { navigationMenu(canShowSidebar: sidebarFits) }
                        Text(LocalizedStringKey(filter.rawValue), bundle: .module)
                            .font(theme.typography.title)
                        Spacer()
                        ESearchField(LocalizedStringResource("Search devices", bundle: .atURL(Bundle.module.bundleURL)), text: $query)
                            .frame(maxWidth: 190)
                        addButton
                    }
                    .padding(.horizontal, theme.spacing.group)
                    HStack {
                        Button { sortAscending = !(sortAscending ?? false) } label: {
                            HStack { text("Name"); Image(lucide: sortAscending == false ? "chevron-down" : "chevron-up") }
                        }
                        .buttonStyle(.plain)
                        Spacer()
                        text("Status").frame(width: 76, alignment: .leading)
                        if inspectorFits { text("Connection").frame(width: 74, alignment: .leading) }
                    }
                    .font(theme.typography.secondary)
                    .foregroundStyle(theme.colors.secondaryText)
                    .padding(.horizontal, theme.spacing.group * 2)
                    Divider()
                    if matches.isEmpty {
                        EStateView(.empty, title: text("No matching devices"), systemImage: "search") {
                            EButton(LocalizedStringResource("Clear filters", bundle: .atURL(Bundle.module.bundleURL))) {
                                query = ""
                                filter = .all
                            }
                        }
                        Spacer()
                    } else {
                        List(selection: Binding(get: { device?.id }, set: { selection = $0 })) {
                            ForEach(matches) { entry in
                                HStack {
                                    Label(entry.name, lucide: entry.symbol)
                                    Spacer()
                                    status(entry).frame(width: 76, alignment: .leading)
                                    if inspectorFits { Text(verbatim: entry.connection).frame(width: 74, alignment: .leading) }
                                }
                                .padding(.vertical, theme.spacing.inline)
                                .tag(entry.id)
                            }
                        }
                        .listStyle(.inset)
                        .scrollContentBackground(.hidden)
                    }
                    HStack {
                        Text("\(matches.count) devices, \(matches.filter(\.online).count) online", bundle: .module)
                            .font(theme.typography.secondary).foregroundStyle(theme.colors.secondaryText)
                        Spacer()
                        if !inspectorFits, device != nil { Button { panel = .details } label: { text("Device details") } }
                    }
                    .padding(.horizontal, theme.spacing.group)
                }
                .padding(.vertical, theme.spacing.group)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.colors.surface)
                if inspectorFits {
                    Divider()
                    inspector.frame(width: min(295, max(205, geometry.size.width * 0.26)))
                }
            }
        }
        .font(theme.typography.body)
        .eSheet(item: $panel) { item in
            ESheet(title: text(item.rawValue), onClose: { panel = nil }) {
                panelContent(item)
            } footer: { EmptyView() }
            .frame(width: 380, height: 440)
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: theme.spacing.group) {
            HStack { Spacer(); Button { sidebarVisible = false } label: { Image(lucide: "panel-left") }
                .accessibilityLabel(text("Hide sidebar")) }
            .buttonStyle(.plain)
            text("Devices").font(theme.typography.secondary).foregroundStyle(theme.colors.secondaryText)
            ForEach(Filter.allCases, id: \.self) { item in
                Button { filter = item } label: {
                    EItemRow(isSelected: item == filter) {
                        Label { text(item.rawValue) } icon: { Image(lucide: item.icon) }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(devices.filter(item.includes).count.formatted())
                            .foregroundStyle(item == filter ? theme.colors.text : theme.colors.secondaryText)
                    }
                }.buttonStyle(.plain)
            }
            text("Tools").font(theme.typography.secondary).foregroundStyle(theme.colors.secondaryText)
            tool(.apps, symbol: "square-dashed")
            tool(.files, symbol: "folder")
            tool(.logs, symbol: "text-align-start")
            Spacer()
            Button(action: openSettings) { Label { text("Settings") } icon: { Image(lucide: "settings") } }
                .buttonStyle(.plain)
        }
        .padding(theme.spacing.group)
        .frame(maxHeight: .infinity)
        .background {
            if scheme == .light && contrast == .standard {
                theme.colors.sidebarSurface
            } else {
                Rectangle().fill(.regularMaterial)
            }
        }
    }

    private func tool(_ item: Panel, symbol: String) -> some View {
        Button { panel = item } label: { Label { text(item.rawValue) } icon: { Image(lucide: symbol) } }
            .buttonStyle(.plain)
    }

    private func navigationMenu(canShowSidebar: Bool) -> some View {
        EDropdown {
            if canShowSidebar { EAction(text("Show sidebar")) { sidebarVisible = true } }
            ForEach(Filter.allCases, id: \.self) { item in EAction(text(item.rawValue)) { filter = item } }
            Divider()
            tool(.apps, symbol: "square-dashed"); tool(.files, symbol: "folder"); tool(.logs, symbol: "text-align-start")
            EAction(text("Settings"), action: openSettings)
        } label: { Image(lucide: "panel-left") }
        .accessibilityLabel(text("Devices"))
        .fixedSize()
    }

    private var addButton: some View {
        EPopover(isPresented: $adding) { show in
            EButton(text("Add sample device"), iconOnly: true, action: show) { EIcon("plus") }
        } content: { dismiss in
            VStack(alignment: .leading) {
                EInput(text("Device name"), text: $name)
                EButton(emphasis: .primary) {
                    let entry = Device(name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                                       connection: "Wi-Fi", online: true, battery: 100, used: 0)
                    devices.append(entry)
                    filter = .all
                    selection = entry.id
                    query = ""
                    name = ""
                    dismiss()
                } label: { text("Add sample device") }
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.defaultAction)
            }.padding().frame(width: 245)
        }
    }

    private var inspector: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: theme.spacing.section) {
                HStack {
                    text("Device details").font(theme.typography.sectionTitle)
                    Spacer()
                    if let device {
                        EDropdown {
                            EAction(text(device.online ? "Mark offline" : "Mark online")) {
                                if let i = devices.firstIndex(where: { $0.id == device.id }) { devices[i].online.toggle() }
                            }
                        } label: { Image(lucide: "circle-ellipsis") }
                        .menuStyle(.borderlessButton).fixedSize()
                        .accessibilityLabel(text("Actions"))
                    }
                }
                if let device { details(device) }
            }.padding(theme.spacing.group)
        }.frame(maxHeight: .infinity).background(theme.colors.background)
    }

    private func details(_ device: Device) -> some View {
        VStack(spacing: theme.spacing.section) {
            illustration(device)
            Text(verbatim: device.name).font(theme.typography.title)
            status(device)
            ViewThatFits(in: .horizontal) {
                HStack { actions }
                VStack { actions }
            }.disabled(!device.online)
            Divider()
            VStack(alignment: .leading, spacing: theme.spacing.group) {
                text("Device information").font(theme.typography.sectionTitle)
                ELabelValue(text("System version"), value: Text("Android 15"))
                ELabelValue(text("Connection"), value: Text(verbatim: device.connection))
                ELabelValue(text("Battery"), value: Text(verbatim: (Double(device.battery) / 100).formatted(.percent)))
                ELabelValue(text("Storage"), value: Text(verbatim: "\(device.used) / 128 GB"))
                ProgressView(value: Double(device.used), total: 128)
                    .accessibilityLabel(text("Storage"))
            }
        }.frame(maxWidth: .infinity)
    }

    @ViewBuilder private var actions: some View {
        EButton(emphasis: .primary) { panel = .mirror } label: { text("Mirror") }
        EButton { capturedAt = .now; panel = .screenshot } label: { text("Screenshot") }
    }

    private func illustration(_ device: Device, time: Date? = nil) -> some View {
        let bezel = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return ZStack(alignment: .top) {
            LinearGradient(colors: [theme.colors.accent.opacity(0.28), theme.colors.secondaryText.opacity(0.55)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .overlay(alignment: .bottomLeading) {
                    Circle().fill(.white.opacity(0.22)).scaleEffect(2).offset(x: -32, y: 35)
                }
                .clipShape(bezel)
            Circle().fill(.black.opacity(0.8)).frame(width: 3, height: 3).padding(.top, 5)
            if let time {
                Text(time, format: .dateTime.hour().minute().second())
                    .font(theme.typography.sectionTitle.monospacedDigit()).padding(.top, 24)
            }
        }
            .overlay(bezel.strokeBorder(.black.opacity(0.8), lineWidth: 3))
            .aspectRatio(device.name == "Pixel Tablet" ? 0.72 : 0.48, contentMode: .fit)
            .frame(height: time == nil ? 115 : 228)
            .accessibilityHidden(true)
    }

    private func status(_ entry: Device) -> some View {
        HStack(spacing: theme.spacing.inline) {
            Circle().fill(entry.online ? theme.colors.success : theme.colors.tertiaryText).frame(width: 6, height: 6)
            text(entry.online ? "Online" : "Offline")
        }
    }

    @ViewBuilder private func panelContent(_ item: Panel) -> some View {
        switch item {
        case .details:
            if let device { details(device) }
        case .mirror, .screenshot:
            if let device {
                if item == .mirror {
                    TimelineView(.periodic(from: .now, by: 1)) { tick in illustration(device, time: tick.date) }
                } else {
                    illustration(device, time: capturedAt)
                }
                Text(verbatim: device.name).font(theme.typography.title)
                text("Sample device screen").foregroundStyle(theme.colors.secondaryText)
            }
        case .apps:
            ForEach(["Camera", "Calendar", "Contacts"], id: \.self) { app in Label { text(app) } icon: { Image(lucide: "app-window") } }
        case .files:
            ForEach(["DCIM", "Download", "Documents"], id: \.self) { folder in Label(folder, lucide: "folder") }
        case .logs:
            ForEach(devices) { entry in HStack { Text(verbatim: entry.name); Spacer(); status(entry) } }
        }
    }

    private func text(_ key: String) -> Text { Text(LocalizedStringKey(key), bundle: .module) }
}
#endif
