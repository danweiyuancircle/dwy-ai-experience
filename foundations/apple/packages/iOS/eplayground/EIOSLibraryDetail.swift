struct EIOSLibraryItem: Identifiable, Hashable {
    let id: Int
    let title, icon, kind, location, size, created, updated, summary: String
    var files: [String] = []
    var separatesAttributes: Bool { !files.isEmpty }

    static func samples(_ t: IOSPlaygroundChrome) -> [Self] {
        [
            Self(id: 0, title: t("Travel notes", "旅行手记"), icon: "map", kind: t("Note", "笔记"),
                 location: t("Personal / Travel", "个人 / 旅行"), size: "24 KB", created: "2026-06-01", updated: "2026-06-08",
                 summary: t("Start at the old station, follow the river and reach the lighthouse by sunset.",
                            "从老车站出发，沿河步道向北，日落前抵达灯塔。")),
            Self(id: 1, title: t("Design references", "设计参考"), icon: "swatch-book", kind: t("Board", "画板"),
                 location: t("Work / Design", "工作 / 设计"), size: "8 MB", created: "2026-06-02", updated: "2026-06-07",
                 summary: t("Typography, color and navigation studies for the library.", "资料库的字体、配色与导航参考。")),
            Self(id: 2, title: t("Reading list", "阅读清单"), icon: "library", kind: t("List", "清单"),
                 location: t("Personal / Books", "个人 / 书籍"), size: "12 KB", created: "2026-05-12", updated: "2026-06-05",
                 summary: t("This month: architecture, city walks and photography.", "本月阅读主题包括建筑、城市漫步和摄影。")),
            Self(id: 3, title: t("Project files", "项目文件"), icon: "folder", kind: t("Folder", "文件夹"),
                 location: t("Work / Library", "工作 / 资料库"), size: "16 MB", created: "2026-05-03", updated: "2026-06-04",
                 summary: t("Library redesign documents and handoff assets.", "资料库改版文档与交付素材。"),
                 files: [t("Brief.pdf", "需求说明.pdf"), t("Prototype.fig", "交互原型.fig"), t("Assets.zip", "设计素材.zip")])
        ]
    }
}

#if os(iOS)
import EIosKit
import SwiftUI

struct EIOSLibraryDetail: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.locale) private var locale
    @State private var showAttributes = false
    let item: EIOSLibraryItem
    let openDetail: (() -> Void)?

    private var t: IOSPlaygroundChrome { IOSPlaygroundChrome(locale: locale) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: theme.spacing.section) {
                HStack(spacing: theme.spacing.controlGroup) {
                    EIcon(item.icon).foregroundStyle(.tint).accessibilityHidden(true)
                    VStack(alignment: .leading) {
                        Text(verbatim: item.title).font(theme.typography.sectionTitle).accessibilityAddTraits(.isHeader)
                        Text(verbatim: "\(item.kind) · \(item.size)").font(theme.typography.secondary)
                            .foregroundStyle(theme.colors.secondary)
                    }
                }
                if let openDetail {
                    summary
                    EButton(action: { showAttributes.toggle() }) {
                        Text(verbatim: showAttributes ? t("Hide attributes", "收起属性") : t("Show attributes", "展开属性"))
                    }
                    if showAttributes { attributes }
                    EButton(emphasis: .primary, action: openDetail) { Text(verbatim: t("Open detail", "打开详情")) }
                } else {
                    if item.separatesAttributes {
                        ESegmented(Text(t("Section", "分区")), selection: $showAttributes) {
                            Text(t("Content", "内容")).tag(false)
                            Text(t("Attributes", "属性")).tag(true)
                        }
                    }
                    if !showAttributes {
                        summary
                        if !item.files.isEmpty {
                            ESettingsGroup {
                                ForEach(item.files, id: \.self) { file in
                                    ESettingsRow.custom { Label(file, lucide: "file-text") }
                                }
                            }
                        }
                    }
                    if !item.separatesAttributes || showAttributes { attributes }
                }
            }
            .padding(theme.spacing.cardInset)
        }
    }

    private var summary: some View {
        ECard {
            Text(verbatim: item.summary).font(theme.typography.body).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var attributes: some View {
        ESettingsGroup {
            attribute(t("Location", "位置"), item.location)
            attribute(t("Type", "类型"), item.kind)
            attribute(t("Size", "大小"), item.size)
            attribute(t("Created", "创建时间"), item.created)
            attribute(t("Modified", "修改时间"), item.updated)
        }
    }

    private func attribute(_ title: String, _ value: String) -> some View {
        ESettingsRow.custom {
            ELabelValue { Text(verbatim: title) } value: { Text(verbatim: value) }
        }
    }
}
#endif
