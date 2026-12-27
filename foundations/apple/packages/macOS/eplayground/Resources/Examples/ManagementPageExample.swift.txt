#if os(macOS)
import SwiftUI
import EMacKit

/// 设备连接、素材筛选和模板开关仅修改本地示例状态，不访问文件或真实设备。
struct ManagementPageExample: View {
    enum Scene { case devices, apps, materials, templates }

    var bundle: Bundle = .main
    var scene: Scene = .devices

    var body: some View {
        switch scene {
        case .devices: devices
        case .apps: apps
        case .materials: materials
        case .templates: templates
        }
    }

    @State private var query = ""
    @State private var onlineOnly = false
    @State private var online: Set<String> = ["Studio Mac", "Pixel 9"]
    @State private var selection: String?
    private let names = ["Studio Mac", "Pixel 9", "Mi TV", "MacBook Air"]

    private var devices: some View {
        EManagementPage(title: Text("Devices", bundle: bundle)) {
            let matches = names.filter {
                (!onlineOnly || online.contains($0)) && (query.isEmpty || $0.localizedStandardContains(query))
            }
            if matches.isEmpty {
                EStateView(.empty, title: resource("No matching devices")) {
                    EButton(resource("Clear search")) {
                        query = ""
                        onlineOnly = false
                    }
                }
            } else {
                ECardGrid(.summary) {
                    ForEach(matches, id: \.self) { name in
                        let connected = online.contains(name)
                        ECardItem(title: Text(verbatim: name),
                                  detail: connected ? Text("Online", bundle: bundle) : Text("Offline", bundle: bundle),
                                  action: { selection = name }) {
                            EIcon(name == "Mi TV" ? "tv" : name == "Pixel 9" ? "smartphone" : "monitor")
                        } actions: {
                            EButton(connected ? resource("Mark offline") : resource("Mark online"),
                                    systemImage: connected ? "wifi-off" : "wifi", iconOnly: true) {
                                if connected { online.remove(name) } else { online.insert(name) }
                            }
                        }
                        .eActionSelected(selection == name)
                    }
                }
            }
        } tools: {
            ESearchField(resource("Search devices"), text: $query)
            ESegmented(resource("Devices"), selection: $onlineOnly) {
                Text("All devices", bundle: bundle).tag(false)
                Text("Online devices", bundle: bundle).tag(true)
            }
        }
    }

    @Environment(\.locale) private var locale
    @State private var appQuery = ""
    @State private var selectedPackage: String?
    @State private var appType = AppType.thirdParty
    @State private var reversed = false
    private enum AppType { case thirdParty, system, all }

    private var apps: some View {
        let applications: [(name: String, package: String, icon: String, type: AppType)] = [
            (appName("Orbit Video"), "com.orbit.tv", "tv", .thirdParty),
            (appName("Photos"), "com.orbit.gallery", "image", .thirdParty),
            (appName("Files"), "com.orbit.files", "folder", .thirdParty),
            (appName("Terminal"), "com.orbit.shell", "terminal", .thirdParty),
            (appName("Browser"), "com.orbit.browser", "globe", .thirdParty),
            (appName("Music"), "com.orbit.music", "music", .thirdParty),
            (appName("Notes"), "com.orbit.notes", "notebook", .thirdParty),
            (appName("Maps"), "com.orbit.maps", "map", .thirdParty),
            (appName("Camera"), "com.android.camera", "camera", .system),
            (appName("Calendar"), "com.android.calendar", "calendar", .system)
        ]
        return EManagementPage(title: Text("Applications", bundle: bundle),
                               subtitle: selectedPackage.map { Text(verbatim: $0) }) {
            let matches = applications.filter {
                (appType == .all || $0.type == appType) &&
                    (appQuery.isEmpty || $0.name.localizedStandardContains(appQuery) ||
                        $0.package.localizedStandardContains(appQuery))
            }
            if matches.isEmpty {
                EStateView(.empty, title: resource("No matching apps")) {
                    EButton(resource("Clear filters")) {
                        appQuery = ""
                        appType = .all
                    }
                }
            } else {
                ECardGrid(.tile) {
                    ForEach(reversed ? Array(matches.reversed()) : matches, id: \.package) { app in
                        ECardItem(title: Text(verbatim: app.name), action: { selectedPackage = app.package }) {
                            EIcon(app.icon)
                        } actions: {
                            EDropdown(resource("More actions"), systemImage: "ellipsis") {
                                EAction(resource("Show package name"), systemImage: "info") {
                                    selectedPackage = app.package
                                }
                                EAction(resource("Search by package"), systemImage: "search") {
                                    appQuery = app.package
                                }
                            }
                        }
                        .eActionSelected(selectedPackage == app.package)
                    }
                }
            }
        } tools: {
            ESearchField(resource("Search apps or packages"), text: $appQuery)
            ESegmented(resource("App type"), selection: $appType) {
                Text("Third-party", bundle: bundle).tag(AppType.thirdParty)
                Text("System", bundle: bundle).tag(AppType.system)
                Text("All", bundle: bundle).tag(AppType.all)
            }
            EButton(resource("Reverse order"), systemImage: "arrow-up-down", iconOnly: true) {
                reversed.toggle()
            }
            .eActionSelected(reversed)
            .help(Text("Reverse order", bundle: bundle))
        }
    }

    private func appName(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: nil, table: nil, localizations: [locale.language])
    }

    private enum Kind { case all, image, audio, video }
    @State private var kind = Kind.all
    @State private var assetQuery = ""
    @State private var selectedAsset: String?
    private let assets: [(name: String, kind: Kind, icon: String)] = [
        ("Sunrise.jpg", .image, "sun"), ("Cabin.jpg", .image, "house"),
        ("Forest.png", .image, "map"), ("Night.jpg", .image, "moon"),
        ("Coast.png", .image, "camera"), ("Alps.jpg", .image, "image"),
        ("Waves.wav", .audio, "volume-2"), ("Birds.wav", .audio, "radio"),
        ("Rain.wav", .audio, "volume-1"), ("Piano.mp3", .audio, "music"),
        ("Intro.mov", .video, "circle-play"), ("City.mp4", .video, "film")
    ]

    private var materials: some View {
        EManagementPage(title: Text("Asset library", bundle: bundle)) {
            let matches = assets.filter {
                (kind == .all || $0.kind == kind) &&
                    (assetQuery.isEmpty || $0.name.localizedStandardContains(assetQuery))
            }
            if matches.isEmpty {
                EStateView(.empty, title: resource("No matching assets")) {
                    EButton(resource("Clear filters")) {
                        assetQuery = ""
                        kind = .all
                    }
                }
            } else {
                ECardGrid(.tile) {
                    ForEach(matches, id: \.name) { item in
                        ECardItem(title: Text(verbatim: item.name), action: { selectedAsset = item.name }) {
                            EIcon(item.icon)
                        } actions: {
                            EDropdown(resource("More actions"), systemImage: "ellipsis") {
                                EAction(resource("Filter by type")) {
                                    kind = item.kind
                                    assetQuery = ""
                                }
                                EAction(resource("Show only this asset")) {
                                    assetQuery = item.name
                                }
                            }
                        }
                        .eActionSelected(selectedAsset == item.name)
                    }
                }
            }
        } tools: {
            ESearchField(resource("Search assets"), text: $assetQuery)
            ESegmented(resource("Asset type"), selection: $kind) {
                Text("All", bundle: bundle).tag(Kind.all)
                Text("Images", bundle: bundle).tag(Kind.image)
                Text("Audio", bundle: bundle).tag(Kind.audio)
                Text("Video", bundle: bundle).tag(Kind.video)
            }
        }
    }

    @State private var markdown = true
    @State private var plainText = true
    @State private var html = false
    @State private var json = true

    private var templates: some View {
        EManagementPage(title: Text("New file templates", bundle: bundle), layout: .fill) {
            List {
                ESettingsRow.toggle(Text(verbatim: "Markdown"), systemImage: "file-text",
                                    detail: Text(verbatim: ".md"), isOn: $markdown)
                ESettingsRow.toggle(Text("Text document", bundle: bundle), systemImage: "file",
                                    detail: Text(verbatim: ".txt"), isOn: $plainText)
                ESettingsRow.toggle(Text(verbatim: "HTML"), systemImage: "code",
                                    detail: Text(verbatim: ".html"), isOn: $html)
                ESettingsRow.toggle(Text(verbatim: "JSON"), systemImage: "file-type",
                                    detail: Text(verbatim: ".json"), isOn: $json)
            }
            .modifier(EManagementListStyle())
            .frame(maxWidth: 640)
        } footer: {
            Text(verbatim: [markdown, plainText, html, json].filter { $0 }.count.formatted() + " / 4")
                .font(.caption).monospacedDigit()
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
