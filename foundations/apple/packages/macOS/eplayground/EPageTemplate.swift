#if os(macOS)
import SwiftUI

/// 整页预览与可复制源码共用同一组示例。启动参数使用稳定的英文标识。
enum EPageTemplate: String, CaseIterable {
    case devices, apps, materials, templates, settings, properties, editor, empty, failure

    var source: EPlaygroundComponent {
        switch self {
        case .devices, .apps, .materials, .templates: .managementPage
        case .settings, .properties: .settingsPage
        case .editor: .editorPage
        case .empty, .failure: .stateView
        }
    }

    var invocation: String {
        switch self {
        case .devices, .apps, .materials, .templates, .empty, .failure:
            "\(source.fixtureName)(scene: .\(rawValue))"
        case .properties: "\(source.fixtureName)(properties: true)"
        case .settings, .editor: "\(source.fixtureName)()"
        }
    }

    func title(locale: Locale) -> String {
        Bundle.module.localizedString(forKey: rawValue, value: nil, table: "Pages", localizations: [locale.language])
    }

    @ViewBuilder var preview: some View {
        switch self {
        case .devices: ManagementPageExample(bundle: .module)
        case .apps: ManagementPageExample(bundle: .module, scene: .apps)
        case .materials: ManagementPageExample(bundle: .module, scene: .materials)
        case .templates: ManagementPageExample(bundle: .module, scene: .templates)
        case .settings: SettingsPageExample(bundle: .module)
        case .properties: SettingsPageExample(bundle: .module, properties: true)
        case .editor: EditorPageExample(bundle: .module)
        case .empty: StateViewExample(bundle: .module, scene: .empty)
        case .failure: StateViewExample(bundle: .module, scene: .failure)
        }
    }
}
#endif
