#if os(iOS)
import SwiftUI

/// 组件到真实编译 fixture 的穷举映射；新增组件漏写这里会在编译期报 switch 不完整。
struct EIOSPlaygroundFixture: View {
    let component: IOSPlaygroundComponent
    var scenario = IOSPlaygroundScenario.normal

    @ViewBuilder var body: some View {
        switch component {
        case .button: ButtonExample(isBusy: scenario == .busy)
        case .proActionButton: ProActionButtonExample(isBusy: scenario == .busy)
        case .icon: IconExample()
        case .keyboardButton: KeyboardButtonExample()
        case .copyAction: CopyButtonExample()
        case .shareButton: ShareButtonExample()
        case .feedbackCenter: FeedbackCenterExample()
        case .menu: DropdownExample(isEmpty: scenario == .empty)
        case .menuItem: ActionExample()
        case .swipeAction: SwipeActionExample()
        case .actionGroup: ActionGroupExample(isBusy: scenario == .busy)
        case .picker: SegmentedExample()
        case .toggle: ToggleExample()
        case .textField: InputExample(isInvalid: scenario == .invalid)
        case .field: FieldExample(isInvalid: scenario == .invalid)
        case .form: FormExample(isBusy: scenario == .busy, isInvalid: scenario == .invalid)
        case .card: CardExample()
        case .settingsRow: SettingsGroupExample()
        case .labelValue: LabelValueExample()
        case .badge: BadgeExample()
        case .tag: TagExample()
        case .stateView: StateViewExample()
        case .toast: ToastExample()
        case .loading: LoadingExample()
        case .progress: ProgressExample()
        case .videoPlayer: VideoPlayerExample()
        case .alert: AlertExample()
        case .sheet: SheetExample()
        case .popover: PopoverExample()
        }
    }
}
#endif
