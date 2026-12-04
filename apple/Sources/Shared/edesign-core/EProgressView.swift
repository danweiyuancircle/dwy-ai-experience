import SwiftUI

/// 系统进度指示器。无进度值时使用原生活动指示器，有值时由系统绘制进度条。
/// 继承宿主主题、控件尺寸及可访问性配置，业务任务动作由调用方管理。
public struct EProgressView: View {
    private let title: Text?
    private let progress: Double?
    private let total: Double

    public init() {
        title = nil
        progress = nil
        total = 1
    }

    public init(_ title: Text, value: Double? = nil, total: Double = 1) {
        self.title = title
        self.progress = value
        self.total = total
    }

    public init(_ title: LocalizedStringKey) {
        self.init(Text(title))
    }

    public init<Title: StringProtocol>(_ title: Title) {
        self.init(Text(verbatim: String(title)))
    }

    public init(value: Double, total: Double = 1) {
        title = nil
        progress = value
        self.total = total
    }

    public var body: some View {
        if let progress, let title {
            ProgressView(value: progress, total: total) { title }
        } else if let progress {
            ProgressView(value: progress, total: total)
        } else if let title {
            ProgressView { title }
        } else {
            ProgressView()
        }
    }
}
