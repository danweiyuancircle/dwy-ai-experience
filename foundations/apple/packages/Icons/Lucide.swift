import SwiftUI
import OSLog

private let iconLog = Logger(subsystem: "ELucide", category: "Lucide")

#if os(macOS)
public extension NSImage {
    /// 仅查找共享目录中的 Lucide 短横线名称，适用于允许缺图的系统菜单。
    static func lucideIfAvailable(_ name: String) -> NSImage? {
        Bundle.module.image(forResource: NSImage.Name("lucide-" + name))
    }

    /// 加载模板图标。动态名称缺失时标记为未知，不向系统符号库查询。
    static func lucide(_ name: String) -> NSImage {
        if let image = lucideIfAvailable(name) { return image }
        iconLog.error("Missing Lucide icon: \(name)")
        return lucideIfAvailable("circle-question-mark") ?? NSImage()
    }
}
#elseif os(iOS)
public extension UIImage {
    /// 按 Lucide 短横线名称读取共享模板图标。
    static func lucide(_ name: String) -> UIImage {
        if let image = UIImage(named: "lucide-" + name, in: .module, compatibleWith: nil) {
            return image.withRenderingMode(.alwaysTemplate)
        }
        iconLog.error("Missing Lucide icon: \(name)")
        return UIImage(named: "lucide-circle-question-mark", in: .module, compatibleWith: nil) ?? UIImage()
    }
}
#endif

public extension Image {
    /// 使用共享 Lucide 图标。纯图标按钮应由调用方提供本地化的辅助功能标签。
    init(lucide name: String) {
        #if os(macOS)
        self = Image(nsImage: .lucide(name)).renderingMode(.template)
        #elseif os(iOS)
        self = Image(uiImage: .lucide(name)).renderingMode(.template)
        #endif
    }
}

public extension Label where Title == Text, Icon == Image {
    /// 复用已构造的文本，保留原有本地化和格式。
    init(_ title: Text, lucide name: String) {
        self.init { title } icon: { Image(lucide: name) }
    }

    /// 从所在界面的本地化表读取标题。
    init(_ title: LocalizedStringKey, lucide name: String) {
        self.init(Text(title), lucide: name)
    }

    /// 使用包含资源包信息的本地化标题。
    @_disfavoredOverload
    init(_ title: LocalizedStringResource, lucide name: String) {
        self.init(Text(title), lucide: name)
    }

    /// 动态标题按原文显示，字面量优先走本地化。
    @_disfavoredOverload
    init<S: StringProtocol>(_ title: S, lucide name: String) {
        self.init(Text(title), lucide: name)
    }
}
