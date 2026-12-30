#if os(iOS)
import EIosKit
import EIOSPermission
import SwiftUI

struct EIOSScenes: View {
    @Environment(\.eControlTheme) private var theme
    let page: EIOSDestination
    let material: IOSPreviewOptions.Material
    private var actionPlacement: EControlPlacement { material == .content ? .content : .floating }
    @State private var pinned = Set<Int>()
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @Environment(\.scenePhase) private var phase
    @State private var mode = ThemeMode.system
    @State private var email = ""
    @State private var notification: PermissionState?
    @State private var failure: String?
    @State private var selected = 0
    @State private var reversed = false
    @State private var query = ""

    private var t: IOSPlaygroundChrome { IOSPlaygroundChrome(locale: locale) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            switch page {
            case .motion: motion
            case .workspace: library
            case .account: account
            case .data: EIOSCacheExample()
            case .permissions: permissions
            default: EmptyView()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var motion: some View {
        let names = [t("Reading", "阅读"), t("Writing", "写作"), t("Ideas", "灵感")]
        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(t("Selection and ordering", "选中与排序")).font(.headline)
                Spacer()
                EButton(Text(t("Reverse", "反转顺序")), iconOnly: true) {
                    withAnimation(EMotionPreset.reorder.animation(reduceMotion: reduceMotion)) { reversed.toggle() }
                } icon: {
                    Image(lucide: "arrow-up-down").resizable()
                }
                .eControlPlacement(actionPlacement)
            }
            ForEach(reversed ? [2, 1, 0] : [0, 1, 2], id: \.self) { i in
                Button {
                    withAnimation(EMotionPreset.selection.animation(reduceMotion: reduceMotion)) { selected = i }
                } label: {
                    HStack {
                        Label(names[i], lucide: ["book", "pencil", "lightbulb"][i])
                        Spacer()
                        if pinned.contains(i) { Image(lucide: "bookmark-check").foregroundStyle(theme.colors.secondary) }
                        if selected == i { Image(lucide: "check").foregroundStyle(.tint).transition(.opacity) }
                    }.frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected == i ? .isSelected : [])
            }
            Divider()
            Text(names[selected]).font(.title2.bold()).contentTransition(.opacity)
            Text([t("Continue the last chapter", "继续阅读上一章"), t("Edit a draft", "编辑草稿"), t("Capture a thought", "记录新想法")][selected])
                .foregroundStyle(theme.colors.secondary).id(selected).transition(.opacity)
                .animation(EMotionPreset.page.animation(reduceMotion: reduceMotion), value: selected)
            EButton(emphasis: .primary) {
                withAnimation(EMotionPreset.feedback.animation(reduceMotion: reduceMotion)) {
                    if pinned.contains(selected) { pinned.remove(selected) } else { pinned.insert(selected) }
                }
            } label: {
                Label(pinned.contains(selected) ? t("Unmark", "取消标记") : t("Mark", "标记"),
                      lucide: pinned.contains(selected) ? "bookmark-minus" : "bookmark")
            }.eControlPlacement(actionPlacement)
        }
    }

    private var library: some View {
        EIOSLibraryPreview(actionPlacement: actionPlacement, query: $query)
            .searchable(text: $query, prompt: Text(t("Search library", "搜索资料库")))
    }

    private var account: some View {
        VStack(alignment: .leading, spacing: 16) {
            ESettingsRow.picker(Text(t("Appearance", "外观")), systemImage: "contrast", selection: $mode,
                                options: ThemeMode.allCases.map { EDropdownOption($0, Text($0.displayName)) })
            EInput(Text(t("Email", "邮箱")), text: $email)
                .textInputAutocapitalization(.never).keyboardType(.emailAddress).autocorrectionDisabled()
            if !email.isEmpty {
                Text(EEmailPasswordRules.isValidEmail(email) ? t("Valid format", "格式正确") : t("Check your email format", "请检查邮箱格式"))
            }
            Text(t("Local format check only. No account is created.", "仅在本地检查格式，不创建账户。"))
                .font(.footnote).foregroundStyle(theme.colors.secondary)
        }
        .padding(theme.spacing.cardInset)
        .background(theme.colors.surface, in: RoundedRectangle(cornerRadius: theme.radius.card, style: .continuous))
        .environment(\.colorScheme, mode.colorScheme ?? scheme)
    }

    private var permissions: some View {
        VStack(alignment: .leading, spacing: 16) {
            LabeledContent(t("Notifications", "通知"), value: notification?.rawValue ?? "—")
            if notification == .denied {
                EPermissionExplanation(title: t("Notifications disabled", "通知已关闭"),
                    message: t("Enable notifications in Settings.", "可在系统设置中允许通知。"),
                    settingsTitle: t("Open Settings", "打开设置"), retryTitle: t("Check again", "重新检查"),
                    openSettings: {
                        if !(await EPermissions.openSettings()) { failure = t("Settings unavailable", "无法打开系统设置") }
                    }, retry: { await refresh() })
            } else {
                Text(t("Receive reminders when a task finishes.", "允许通知后，应用可在任务完成时提醒你。"))
                EButton {
                    await refresh(request: notification == .notDetermined)
                } label: { Text(notification == .notDetermined ? t("Request access", "申请通知权限") : t("Refresh", "刷新状态")) }
                    .eControlPlacement(actionPlacement)
            }
            if let failure { Text(failure).foregroundStyle(theme.colors.danger) }
        }.task(id: phase) { if phase == .active { await refresh() } }
    }

    private func refresh(request: Bool = false) async {
        let client = EPermissions.notifications()
        do {
            notification = try await (request ? client.request() : client.status())
            failure = nil
        } catch {
            failure = error.localizedDescription
        }
    }
}

/// 两个入口共用数据和交互。切换布局时不重建收藏状态，资料库页另有搜索与筛选。
struct EIOSLibraryPreview: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var iconScale: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var cards = true
    @State private var favorites = Set<Int>()
    @State private var detail: EIOSLibraryItem?
    @State private var preview: EIOSLibraryItem?
    @State private var pendingDetail: EIOSLibraryItem?
    @State private var favoritesOnly = false
    let actionPlacement: EControlPlacement
    let query: Binding<String>?

    private var t: IOSPlaygroundChrome { IOSPlaygroundChrome(locale: locale) }

    var body: some View {
        let search = query?.wrappedValue ?? ""
        let items = EIOSLibraryItem.samples(t).filter {
            (!favoritesOnly || favorites.contains($0.id)) && (search.isEmpty || $0.title.localizedStandardContains(search))
        }
        VStack(alignment: .leading, spacing: theme.spacing.formRow) {
            if query == nil {
                Text(t("Cards and list", "卡片与列表")).font(theme.typography.sectionTitle)
                    .accessibilityAddTraits(.isHeader)
            }
            ESegmented(Text(t("Layout", "布局")), selection: $cards) {
                Text(t("Cards", "卡片")).tag(true)
                Text(t("List", "列表")).tag(false)
            }
            .accessibilityIdentifier("playground.library.layout")
            if query != nil {
                ESegmented(Text(t("Filter", "筛选")), selection: $favoritesOnly) {
                    Text(t("All", "全部")).tag(false)
                    Text(t("Favorites", "收藏")).tag(true)
                }
            }
            if items.isEmpty {
                EStateView(.empty, title: Text(t("No results", "没有匹配的资料")), systemImage: "folder") {
                    EButton(action: {
                        query?.wrappedValue = ""
                        favoritesOnly = false
                    }) { Text(verbatim: t("Clear filters", "清除筛选")) }
                }
            } else if cards {
                let minimum = (query == nil ? 1 : 2) * max(theme.size.action, theme.size.iconHit) + theme.size.iconGlyph * iconScale
                    + 2 * (theme.spacing.controlGroup + theme.spacing.cardInset)
                let column = GridItem(typeSize.isAccessibilitySize ? .flexible() : .adaptive(minimum: minimum),
                                      spacing: theme.spacing.formRow, alignment: .top)
                LazyVGrid(columns: [column], spacing: theme.spacing.formRow) {
                    ForEach(items) { item in
                        ECard {
                            VStack(alignment: .leading, spacing: theme.spacing.controlGroup) {
                                HStack(spacing: theme.spacing.controlGroup) {
                                    EIcon(item.icon).foregroundStyle(.tint).accessibilityHidden(true)
                                    Spacer(minLength: 0)
                                    actions(item)
                                }
                                title(item)
                            }
                        }
                    }
                }
            } else {
                ESettingsGroup {
                    ForEach(items) { item in
                        ESettingsRow.custom {
                            HStack(spacing: theme.spacing.controlGroup) {
                                EIcon(item.icon).foregroundStyle(.tint).accessibilityHidden(true)
                                title(item)
                                Spacer(minLength: 0)
                                actions(item)
                            }
                        }
                    }
                }
            }
        }
        .navigationDestination(item: $detail) { item in
            EIOSLibraryDetail(item: item, openDetail: nil)
                .navigationTitle(t("Library detail", "资料详情"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) { favorite(item.id, title: item.title) }
                }
        }
        .eSheet(item: $preview, onDismiss: {
            // 等速览完全退出后再入栈，避免两次转场争用导航栏。
            if let pendingDetail {
                detail = pendingDetail
                self.pendingDetail = nil
            }
        }) { item in
            ESheet(title: Text(t("Quick look", "速览")), dismissTitle: Text(t("Close", "关闭")),
                   detents: [.medium, .large], actions: { favorite(item.id, title: item.title) }) {
                EIOSLibraryDetail(item: item) {
                    pendingDetail = item
                    preview = nil
                }
            }
        }
    }

    @ViewBuilder private func title(_ item: EIOSLibraryItem) -> some View {
        let label = Text(verbatim: item.title).font(theme.typography.body)
            .foregroundStyle(theme.colors.primary).fixedSize(horizontal: false, vertical: true)
        if query == nil {
            label
        } else {
            EButton(action: { detail = item }) {
                label.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder private func actions(_ item: EIOSLibraryItem) -> some View {
        if query != nil {
            EButton(Text(t("Quick look", "速览")), iconOnly: true) { preview = item } icon: {
                Image(lucide: "eye").resizable()
            }
            .eControlPlacement(actionPlacement)
            .accessibilityValue(Text(verbatim: item.title))
        }
        favorite(item.id, title: item.title)
    }

    private func favorite(_ id: Int, title: String) -> some View {
        let saved = favorites.contains(id)
        return EButton(Text(saved ? t("Unfavorite", "取消收藏") : t("Favorite", "收藏")), iconOnly: true) {
            withAnimation(EMotionPreset.feedback.animation(reduceMotion: reduceMotion)) {
                if saved { favorites.remove(id) } else { favorites.insert(id) }
            }
        } icon: {
            Image(lucide: "star").resizable()
        }
        .eActionSelected(saved)
        .eControlPlacement(actionPlacement)
        .accessibilityValue(Text(verbatim: title))
    }
}

private struct EIOSCacheExample: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.locale) private var locale
    @State private var value = "EIosKit"
    @State private var message = ""
    private let cache = EDiskCache(root: FileManager.default.temporaryDirectory.appendingPathComponent("EIOSPlayground"))
    private let key = "playground-example"

    var body: some View {
        let t = IOSPlaygroundChrome(locale: locale)
        VStack(alignment: .leading, spacing: 16) {
            EInput(Text(t("Sample text", "示例文本")), text: $value)
            LabeledContent("UTF-8", value: EByteCount.compact(UInt64(value.utf8.count)))
            EActionGroup {
                EButton(emphasis: .primary) {
                    do {
                        try cache.save(value, namespace: "example", key: "text", cacheKey: key)
                        message = t("Saved locally", "已写入本地")
                    } catch { message = error.localizedDescription }
                } label: { Text(t("Save", "写入")) }
                EButton {
                    do {
                        let stored = try cache.load(String.self, namespace: "example", key: "text", cacheKey: key)
                        message = stored.map { t("Read ", "读取结果 ") + $0 } ?? t("Empty cache", "暂无缓存")
                    } catch { message = error.localizedDescription }
                } label: { Text(t("Read", "读取")) }
                EButton(role: .destructive) {
                    do {
                        try cache.clear(cacheKey: key)
                        message = t("Cleared", "已清除")
                    } catch { message = error.localizedDescription }
                } label: { Text(t("Clear sample cache", "清除示例缓存")) }
            }
            Text(message).foregroundStyle(theme.colors.secondary)
        }
    }
}
#endif
