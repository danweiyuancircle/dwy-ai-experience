#if os(macOS)
import SwiftUI

public extension View {
    /// 呈现原生付费 sheet。获得权益后，系统关闭 sheet 才回报有效商品，便于接续原操作。
    @MainActor
    func ePaywall(
        isPresented: Binding<Bool>,
        configuration: EPaywallConfiguration,
        store: EPurchaseStore,
        onUnlocked: @escaping @MainActor (Set<String>) -> Void = { _ in }
    ) -> some View {
        modifier(EPaywallPresentation(
            isPresented: isPresented, configuration: configuration, store: store, onUnlocked: onUnlocked
        ))
    }
}

/// 供宿主已有设置页或原生模态窗口嵌入的购买内容，共用完整购买和恢复流程。
public struct EPaywallView<Summary: View, Details: View>: View {
    private let configuration: EPaywallConfiguration
    private let store: EPurchaseStore
    private let scrollsContent: Bool
    private let onUnlocked: @MainActor (Set<String>) -> Void
    private let onClose: (() -> Void)?
    private let summary: Summary
    private let details: Details
    @State private var flow = EPurchaseFlow()

    /// 滚动布局固定购买按钮。嵌入模式直接回报权益，窗口收起及收起后的操作由宿主管理。
    public init(
        configuration: EPaywallConfiguration,
        store: EPurchaseStore,
        scrollsContent: Bool,
        onClose: (() -> Void)? = nil,
        onUnlocked: @escaping @MainActor (Set<String>) -> Void = { _ in },
        @ViewBuilder summary: () -> Summary,
        @ViewBuilder details: () -> Details
    ) {
        self.configuration = configuration
        self.store = store
        self.scrollsContent = scrollsContent
        self.onClose = onClose
        self.onUnlocked = onUnlocked
        self.summary = summary()
        self.details = details()
    }

    public var body: some View {
        EPaywallContent(
            configuration: configuration, store: store, flow: flow, scrollsContent: scrollsContent,
            summary: summary, details: details, close: onClose
        ) {
            let products = flow.takeUnlocked()
            if !products.isEmpty { onUnlocked(products) }
        }
    }
}

public extension EPaywallView where Summary == EmptyView, Details == EmptyView {
    /// 标准付费页只需方案、权益和商店，嵌入时由宿主管理关闭与购买后的路由。
    init(configuration: EPaywallConfiguration, store: EPurchaseStore, onClose: @escaping () -> Void,
         onUnlocked: @escaping @MainActor (Set<String>) -> Void = { _ in }) {
        self.init(configuration: configuration, store: store, scrollsContent: true, onClose: onClose,
                  onUnlocked: onUnlocked, summary: { EmptyView() }, details: { EmptyView() })
    }
}

private struct EPaywallPresentation: ViewModifier {
    @Binding var isPresented: Bool
    let configuration: EPaywallConfiguration
    let store: EPurchaseStore
    let onUnlocked: @MainActor (Set<String>) -> Void
    @State private var flow = EPurchaseFlow()

    func body(content: Content) -> some View {
        content.eSheet(isPresented: $isPresented, onDismiss: {
            let products = flow.dismissed()
            if !products.isEmpty { onUnlocked(products) }
        }) {
            EPaywallContent(
                configuration: configuration, store: store, flow: flow, scrollsContent: true,
                summary: EmptyView(), details: EmptyView(), close: { isPresented = false }
            ) {
                isPresented = false
            }
            .frame(minWidth: 320, idealWidth: 640, minHeight: 380, idealHeight: 720)
            .presentationSizing(.fitted)
        }
    }
}

private struct EPaywallContent<Summary: View, Details: View>: View {
    @Environment(\.eControlTheme) private var theme
    @State private var detailsPlanID: String?
    @State private var selectedProductID: String?
    @State private var session: Int?
    let configuration: EPaywallConfiguration
    let store: EPurchaseStore
    let flow: EPurchaseFlow
    let scrollsContent: Bool
    let summary: Summary
    let details: Details
    let close: (() -> Void)?
    let finishUnlock: () -> Void

    var body: some View {
        let snapshot = store.snapshot()
        let plan = configuration.selectedPlan(id: selectedProductID, snapshot: snapshot)
        VStack(spacing: 0) {
            if let close {
                EBusinessSheetHeader(title: Text(verbatim: configuration.title), onClose: close)
            }
            if scrollsContent {
                ScrollView { purchaseContent(plan: plan, snapshot: snapshot) }
                Divider().overlay(theme.colors.separator)
            } else {
                purchaseContent(plan: plan, snapshot: snapshot)
            }
            footer(plan, snapshot: snapshot)
        }
        .background(theme.colors.background)
        .task {
            session = flow.begin()
            if !configuration.plans.isEmpty { await flow.load(store: store) }
        }
        .onDisappear { flow.deactivate(session) }
        .onChange(of: pendingApproved(in: snapshot)) { _, approved in
            if approved, flow.isCurrent(session), flow.confirmPending(store.snapshot().purchasedProductIDs) {
                finishUnlock()
            }
        }
        .interactiveDismissDisabled(isCompletingTransaction)
    }

    private var isCompletingTransaction: Bool { flow.operation == .buying || flow.operation == .restoring }

    private func pendingApproved(in snapshot: EPurchaseSnapshot) -> Bool {
        guard flow.operation == .idle, let id = flow.pendingProductID else { return false }
        return snapshot.purchasedProductIDs.contains(id)
    }

    private func purchaseContent(plan: EPaywallPlan?, snapshot: EPurchaseSnapshot) -> some View {
        VStack(spacing: theme.spacing.section) {
            if let subtitle = configuration.subtitle {
                Text(verbatim: subtitle).font(theme.typography.secondary).foregroundStyle(theme.colors.secondaryText)
                    .multilineTextAlignment(.center)
            }
            summary
            loadingStatus(snapshot)
            if let message = configuration.planNotice {
                Text(verbatim: message).font(theme.typography.secondary).foregroundStyle(theme.colors.secondaryText)
                    .multilineTextAlignment(.center)
            }
            VStack(spacing: theme.spacing.controlGroup) {
                ForEach(configuration.plans) { option in
                    planRow(option, selected: option.id == plan?.id, snapshot: snapshot)
                }
            }
            if !configuration.features.isEmpty { featureComparison }
            details
            if let url = configuration.manageSubscriptionURL {
                Link(destination: url) { Text("Manage subscription", tableName: "Purchase", bundle: .module) }
            }
            restoreButton
            if configuration.termsURL != nil || configuration.privacyURL != nil {
                HStack(spacing: theme.spacing.group) {
                    if let url = configuration.termsURL {
                        Link(destination: url) {
                            Text("Terms of Use", tableName: "Purchase", bundle: .module)
                        }
                    }
                    if let url = configuration.privacyURL {
                        Link(destination: url) {
                            Text("Privacy Policy", tableName: "Purchase", bundle: .module)
                        }
                    }
                }
                .font(theme.typography.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(theme.spacing.pageInset)
    }

    private func planRow(_ plan: EPaywallPlan, selected: Bool, snapshot: EPurchaseSnapshot) -> some View {
        let owned = snapshot.purchasedProductIDs.contains(plan.id)
        return ECard {
            HStack(spacing: theme.spacing.group) {
                Image(lucide: owned ? "circle-check" : selected ? "circle-dot" : "circle")
                    .font(theme.typography.title)
                    .foregroundStyle(selected || owned ? theme.accent : theme.colors.secondaryText)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
                VStack(alignment: .leading, spacing: theme.spacing.inline) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: theme.spacing.group) {
                            planTitle(plan).fixedSize()
                            Spacer(minLength: 0)
                            priceText(plan, snapshot: snapshot).font(theme.typography.sectionTitle).fixedSize()
                        }
                        VStack(alignment: .leading, spacing: theme.spacing.inline) {
                            planTitle(plan)
                            priceText(plan, snapshot: snapshot).font(theme.typography.sectionTitle)
                        }
                    }
                    .allowsHitTesting(false)
                    HStack(spacing: theme.spacing.inline) {
                        if let detail = plan.detail {
                            Text(verbatim: detail).font(theme.typography.secondary)
                                .foregroundStyle(theme.colors.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                                .allowsHitTesting(false)
                        }
                        if plan.billing == .monthly || plan.billing == .annual,
                           let text = configuration.subscriptionDetails {
                            subscriptionLink(plan.id, text: text)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: theme.actionHeight + theme.spacing.group)
            // 背景按钮延伸到卡片边缘，说明链接独立响应，不受商品加载状态影响。
            .background {
                Button { selectedProductID = plan.id } label: {
                    Color.clear.contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: plan.title))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("paywall.plan.\(plan.id)")
                .disabled(!snapshot.canPurchase(plan.id) || isCompletingTransaction)
                .padding(-theme.spacing.cardInset)
            }
        }
        .eControlTheme(cardTheme(selected: selected))
    }

    private func subscriptionLink(_ id: String, text: String) -> some View {
        let title = Text("Subscription details", tableName: "Purchase", bundle: .module)
        return Button { detailsPlanID = id } label: {
            HStack(spacing: theme.spacing.inline) {
                Image(lucide: "info").accessibilityHidden(true)
                title
            }
            .font(theme.typography.secondary)
            .foregroundStyle(theme.accent)
            .fixedSize()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("paywall.details.\(id)")
        .popover(isPresented: Binding(
            get: { detailsPlanID == id },
            set: { if !$0 && detailsPlanID == id { detailsPlanID = nil } }
        )) {
            VStack(alignment: .leading, spacing: theme.spacing.controlGroup) {
                title.font(theme.typography.sectionTitle)
                Text(verbatim: text).font(theme.typography.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: 300, alignment: .leading)
            .padding(theme.spacing.pageInset)
        }
    }

    private func cardTheme(selected: Bool) -> EControlTheme {
        var value = theme
        if selected { value.colors.separator = theme.accent }
        return value
    }

    private func planTitle(_ plan: EPaywallPlan) -> some View {
        HStack(spacing: theme.spacing.inline) {
            Text(verbatim: plan.title).font(theme.typography.sectionTitle)
            if plan.isRecommended {
                Text("Recommended", tableName: "Purchase", bundle: .module)
                    .font(theme.typography.caption).foregroundStyle(theme.accent)
                    .padding(.horizontal, theme.spacing.controlGroup).padding(.vertical, theme.spacing.inline / 2)
                    .background(theme.accent.opacity(0.12), in: Capsule())
            }
        }
    }

    private func priceText(_ plan: EPaywallPlan, snapshot: EPurchaseSnapshot) -> Text {
        if snapshot.purchasedProductIDs.contains(plan.id) {
            return Text("Purchased", tableName: "Purchase", bundle: .module)
        }
        guard let price = snapshot.prices[plan.id] else {
            if snapshot.isLoadingProducts || flow.operation == .loading {
                return Text("Loading products…", tableName: "Purchase", bundle: .module)
            }
            return Text("Unavailable", tableName: "Purchase", bundle: .module)
        }
        switch plan.billing {
        case .monthly: return Text("\(price) / month", tableName: "Purchase", bundle: .module)
        case .annual: return Text("\(price) / year", tableName: "Purchase", bundle: .module)
        default: return Text(verbatim: price)
        }
    }

    @ViewBuilder
    private func loadingStatus(_ snapshot: EPurchaseSnapshot) -> some View {
        if flow.operation == .loading || snapshot.isLoadingProducts {
            ProgressView {
                Text("Loading products…", tableName: "Purchase", bundle: .module)
            }
            .controlSize(.small)
        } else if let message = snapshot.loadError {
            VStack(alignment: .leading, spacing: theme.spacing.controlGroup) {
                Text(verbatim: message).foregroundStyle(theme.colors.secondaryText)
                retryButton
            }
        } else if configuration.plans.contains(where: { snapshot.prices[$0.id] == nil && !snapshot.purchasedProductIDs.contains($0.id) }) {
            retryButton
        }
    }

    private var retryButton: some View {
        EButton {
            Task { await flow.load(store: store) }
        } label: {
            Text("Retry loading products", tableName: "Purchase", bundle: .module)
        }
        .disabled(flow.operation != .idle)
    }

    private var featureComparison: some View {
        let showColumns = configuration.features.contains { $0.free != nil || $0.paid != nil }
        let columnWidth = theme.typography.nativeBodySize * 5.5
        return VStack(spacing: 0) {
            if showColumns {
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    (configuration.freeTierTitle.map { Text(verbatim: $0) } ?? Text("Free", tableName: "Purchase", bundle: .module))
                        .frame(width: columnWidth)
                    (configuration.paidTierTitle.map { Text(verbatim: $0) } ?? Text("Paid", tableName: "Purchase", bundle: .module))
                        .foregroundStyle(theme.accent).frame(width: columnWidth)
                }
                .font(theme.typography.secondary.bold())
                .padding(.bottom, theme.spacing.controlGroup)
            }
            ForEach(Array(configuration.features.enumerated()), id: \.offset) { index, feature in
                if index > 0 { Divider().overlay(theme.colors.separator) }
                HStack(spacing: 0) {
                    Text(verbatim: feature.title).frame(maxWidth: .infinity, alignment: .leading)
                    if showColumns {
                        featureValue(feature.free).frame(width: columnWidth).foregroundStyle(theme.colors.secondaryText)
                        featureValue(feature.paid).frame(width: columnWidth).foregroundStyle(theme.accent)
                    }
                }
                .font(theme.typography.body)
                .padding(.vertical, theme.spacing.controlGroup)
            }
        }
    }

    @ViewBuilder
    private func featureValue(_ value: String?) -> some View {
        if let value {
            if value == "✓" {
                Image(lucide: "check").accessibilityLabel(Text("Included", tableName: "Purchase", bundle: .module))
            } else {
                Text(verbatim: value).font(theme.typography.secondary)
            }
        } else {
            Image(lucide: "minus").accessibilityLabel(Text("Not included", tableName: "Purchase", bundle: .module))
        }
    }

    private var restoreButton: some View {
        EButton(isBusy: flow.operation == .restoring) {
            let requestSession = session
            Task {
                guard flow.isCurrent(requestSession) else { return }
                if await flow.restore(configured: configuration.restoreProductIDs, store: store),
                   flow.isCurrent(requestSession) { finishUnlock() }
            }
        } label: {
            Text("Restore Purchases", tableName: "Purchase", bundle: .module)
        }
        .disabled(flow.operation != .idle || configuration.restoreProductIDs.isEmpty)
    }

    private func footer(_ plan: EPaywallPlan?, snapshot: EPurchaseSnapshot) -> some View {
        VStack(spacing: theme.spacing.controlGroup) {
            notice
            if !configuration.plans.isEmpty {
                EButton(emphasis: .primary, isBusy: flow.operation == .buying) {
                    guard let plan else { return }
                    let requestSession = session
                    Task {
                        guard flow.isCurrent(requestSession) else { return }
                        if await flow.buy(plan.id, store: store), flow.isCurrent(requestSession) { finishUnlock() }
                    }
                } label: {
                    Group {
                        if let plan, snapshot.purchasedProductIDs.contains(plan.id) {
                            Text("Purchased", tableName: "Purchase", bundle: .module)
                        } else if let title = plan?.purchaseTitle {
                            Text(verbatim: title)
                        } else {
                            Text("Purchase", tableName: "Purchase", bundle: .module)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .accessibilityIdentifier("paywall.purchase")
                .disabled(flow.operation != .idle || flow.pendingProductID != nil || plan.map { snapshot.canPurchase($0.id) } != true)
            }
            if let plan, !snapshot.purchasedProductIDs.contains(plan.id) {
                let price = priceText(plan, snapshot: snapshot)
                if let suffix = plan.priceSuffix {
                    Text("\(price)\(Text(verbatim: suffix))")
                } else if plan.billing == .monthly || plan.billing == .annual {
                    Text("\(price) · Auto-renews. Cancel anytime.", tableName: "Purchase", bundle: .module)
                } else {
                    price
                }
            }
        }
        .font(theme.typography.secondary)
        .foregroundStyle(theme.colors.secondaryText)
        .multilineTextAlignment(.center)
        .padding(theme.spacing.pageInset)
    }

    @ViewBuilder
    private var notice: some View {
        if let notice = flow.notice {
            Group {
                switch notice {
                case .pending:
                    Text("This purchase is waiting for approval.", tableName: "Purchase", bundle: .module)
                case .noPurchases:
                    Text("There are no eligible purchases to restore.", tableName: "Purchase", bundle: .module)
                case .unconfirmed:
                    Text("Access has not been confirmed for this purchase.", tableName: "Purchase", bundle: .module)
                case let .failed(message):
                    Text(verbatim: message)
                }
            }
            .font(theme.typography.secondary)
            .foregroundStyle(theme.colors.secondaryText)
        }
    }
}
#endif
