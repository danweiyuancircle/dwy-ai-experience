import SwiftUI

// 这些入口保留 SwiftUI 的具体类型和系统交互，调用方可继续使用原生布局、修饰器和导航路径。
public typealias ETextContent = Text
public typealias EImage = Image
public typealias ELabel = Label
public typealias EColor = Color
public typealias ERectangle = Rectangle
public typealias ERoundedRectangle = RoundedRectangle
public typealias ECircle = Circle
public typealias ECapsule = Capsule
public typealias ELinearGradient = LinearGradient
public typealias ERadialGradient = RadialGradient

public typealias EHStack = HStack
public typealias EVStack = VStack
public typealias EZStack = ZStack
public typealias ELazyHStack = LazyHStack
public typealias ELazyVStack = LazyVStack
public typealias ELazyHGrid = LazyHGrid
public typealias ELazyVGrid = LazyVGrid
public typealias EGeometryReader = GeometryReader
public typealias ESpacer = Spacer
public typealias EDivider = Divider
public typealias EScrollView = ScrollView
public typealias EScrollViewReader = ScrollViewReader
public typealias EList = List
public typealias ESection = Section
public typealias EViewThatFits = ViewThatFits
public typealias EGrid = Grid
public typealias EGridRow = GridRow
public typealias EGroup = Group
public typealias EGroupBox = GroupBox
public typealias EForEach = ForEach
public typealias EEmptyView = EmptyView
public typealias ETimelineView = TimelineView

public typealias ENavigationStack = NavigationStack
public typealias ENavigationSplitView = NavigationSplitView
public typealias ENavigationLink = NavigationLink
public typealias ETabView = TabView
/// 在 ETabView 中声明系统标签项，保留原生选择值与角色。
public typealias ETab = Tab

public typealias EToolbarItem = ToolbarItem
public typealias EToolbarItemGroup = ToolbarItemGroup
public typealias EWindowGroup = WindowGroup

#if os(macOS)
public typealias EWindow = Window
public typealias EMenuBarExtra = MenuBarExtra
public typealias ECommandMenu = CommandMenu
public typealias ECommandGroup = CommandGroup
public typealias EHSplitView = HSplitView
#endif

public extension View {
    /// 交给窗口或导航栏呈现。工具栏条目的位置和可用性由宿主管理。
    func eToolbar<Content: ToolbarContent>(
        @ToolbarContentBuilder content: () -> Content
    ) -> some View {
        toolbar(content: content)
    }

    /// 在宿主自带等效入口时移除指定的系统工具栏条目。
    func eToolbar(removing item: ToolbarDefaultItemKind) -> some View {
        toolbar(removing: item)
    }

    #if os(iOS)
    /// 呈现任意原生 sheet 内容，保留系统尺寸和调用方管理的关闭策略。
    /// 触发器需要保持原位时，由页面持有状态并在页面上调用。
    func eSheet<Content: View>(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        sheet(isPresented: isPresented, onDismiss: onDismiss, content: content)
    }

    /// 以模型身份呈现原生 sheet。编辑目标和呈现状态由调用方持有。
    func eSheet<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        sheet(item: item, onDismiss: onDismiss, content: content)
    }

    #endif

    /// 消息非空时呈现，按原文显示。关闭后清空绑定，不自动重试。
    func eAlert(_ title: Text, error: Binding<String?>, dismissTitle: Text) -> some View {
        alert(title, isPresented: Binding(
            get: { error.wrappedValue != nil },
            set: { if !$0 { error.wrappedValue = nil } }
        )) {
            Button(role: .cancel, action: {}) { dismissTitle }
        } message: {
            if let message = error.wrappedValue { Text(verbatim: message) }
        }
    }

    /// 信息、确认及危险操作统一由系统呈现，调用方显式指定按钮角色。
    func eAlert<Actions: View, Message: View>(
        _ title: Text, isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message = { EmptyView() }
    ) -> some View {
        alert(title, isPresented: isPresented, actions: actions, message: message)
    }

    /// 动态标题按原文显示。
    func eAlert<Title: StringProtocol, Actions: View, Message: View>(
        _ title: Title,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message = { EmptyView() }
    ) -> some View {
        alert(title, isPresented: isPresented, actions: actions, message: message)
    }

    /// 保留 SwiftUI 对字符串字面量的本地化查找。
    func eAlert<Actions: View, Message: View>(
        _ title: LocalizedStringKey,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message = { EmptyView() }
    ) -> some View {
        alert(title, isPresented: isPresented, actions: actions, message: message)
    }

    /// 使用发起时的模型值生成操作，选中行变化时仍对应原始目标。
    func eAlert<Title: StringProtocol, Data, Actions: View, Message: View>(
        _ title: Title,
        isPresented: Binding<Bool>,
        presenting data: Data?,
        @ViewBuilder actions: (Data) -> Actions,
        @ViewBuilder message: (Data) -> Message
    ) -> some View {
        alert(title, isPresented: isPresented, presenting: data, actions: actions, message: message)
    }

    /// 使用本地化标题，并保留发起时的数据。
    func eAlert<Data, Actions: View, Message: View>(
        _ title: LocalizedStringKey,
        isPresented: Binding<Bool>,
        presenting data: Data?,
        @ViewBuilder actions: (Data) -> Actions,
        @ViewBuilder message: (Data) -> Message
    ) -> some View {
        alert(title, isPresented: isPresented, presenting: data, actions: actions, message: message)
    }

    /// 由系统选择呈现方式的动作确认，取消和危险角色由调用方声明。
    func eConfirmationDialog<Title: StringProtocol, Actions: View, Message: View>(
        _ title: Title,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message = { EmptyView() }
    ) -> some View {
        confirmationDialog(title, isPresented: isPresented, titleVisibility: titleVisibility,
                           actions: actions, message: message)
    }

    /// 保留调用方 Text 的本地化资源和格式。
    func eConfirmationDialog<Actions: View, Message: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message = { EmptyView() }
    ) -> some View {
        confirmationDialog(title, isPresented: isPresented, titleVisibility: titleVisibility,
                           actions: actions, message: message)
    }

    /// 保留 SwiftUI 对字符串字面量的本地化查找。
    func eConfirmationDialog<Actions: View, Message: View>(
        _ title: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message = { EmptyView() }
    ) -> some View {
        confirmationDialog(title, isPresented: isPresented, titleVisibility: titleVisibility,
                           actions: actions, message: message)
    }

    /// 使用发起时的模型值生成原生确认菜单。
    func eConfirmationDialog<Title: StringProtocol, Data, Actions: View, Message: View>(
        _ title: Title,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: Data?,
        @ViewBuilder actions: (Data) -> Actions,
        @ViewBuilder message: (Data) -> Message
    ) -> some View {
        confirmationDialog(title, isPresented: isPresented, titleVisibility: titleVisibility,
                           presenting: data, actions: actions, message: message)
    }

    /// 使用本地化确认标题，并保留发起时的数据。
    func eConfirmationDialog<Data, Actions: View, Message: View>(
        _ title: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: Data?,
        @ViewBuilder actions: (Data) -> Actions,
        @ViewBuilder message: (Data) -> Message
    ) -> some View {
        confirmationDialog(title, isPresented: isPresented, titleVisibility: titleVisibility,
                           presenting: data, actions: actions, message: message)
    }
}
