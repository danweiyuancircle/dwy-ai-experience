#if os(macOS)
import SwiftUI
import ESharedKit

/// 显示同步进度、待处理数量及最近成功时间，可由宿主显式同步。
public struct EBusinessSyncView: View {
    private let states: (@Sendable () async -> AsyncStream<SyncState>)?
    private let suppliedState: SyncState?
    private let onSynchronize: (@MainActor () async throws -> Void)?
    @Environment(\.eControlTheme) private var theme
    @State private var streamedState: SyncState?
    @State private var failed = false

    /// 订阅同步状态流，不启动自动同步。使用 ESync 时传 `coordinator.states` 与 `coordinator.synchronize`；
    /// 视图只依赖共享的状态模型，不同步的应用不会因此链接 ESync 和 GRDB。
    public init(states: @escaping @Sendable () async -> AsyncStream<SyncState>,
                onSynchronize: (@MainActor () async throws -> Void)? = nil) {
        self.states = states
        self.suppliedState = nil
        self.onSynchronize = onSynchronize
    }

    /// 供已有状态流的宿主展示其快照，nil 表示尚无初始状态。
    public init(state: SyncState?, onSynchronize: (@MainActor () async throws -> Void)? = nil) {
        self.states = nil
        self.suppliedState = state
        self.onSynchronize = onSynchronize
    }

    private var state: SyncState? { states == nil ? suppliedState : streamedState }

    public var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.group) {
            EPageHeader(title: workflowText("sync.title"))
            ECard {
                if let state {
                    content(state)
                } else {
                    EStateView(.loading, title: workflowText("sync.loading"))
                }
            }
            if failed { ETag(workflowText("sync.operationFailed"), tone: .error, icon: EStatusTone.error.symbolName) }
        }
        .task {
            streamedState = nil
            guard let states else { return }
            for await snapshot in await states() {
                guard !Task.isCancelled else { return }
                streamedState = snapshot
            }
        }
        .onChange(of: state?.lastSuccessfulSync) { _, lastSync in
            if lastSync != nil { failed = false }
        }
    }

    private func content(_ state: SyncState) -> some View {
        let presentation = Self.presentation(for: state.phase)
        return VStack(alignment: .leading, spacing: theme.spacing.controlGroup) {
            ETag(workflowText(presentation.title), tone: presentation.tone, icon: presentation.tone.symbolName)
            ELabelValue(workflowText("sync.pending"), value: Text(state.pendingCount, format: .number))
            ELabelValue(workflowText("sync.conflicts"), value: Text(state.conflictCount, format: .number))
            if let lastSync = state.lastSuccessfulSync {
                ELabelValue(workflowText("sync.lastSuccess"), value: Text(lastSync, format: .dateTime))
            }
            if let onSynchronize {
                EButton(emphasis: .secondary, action: { await synchronize(onSynchronize) }) {
                    workflowText("sync.now")
                }
                .disabled(!presentation.canSynchronize)
            }
        }
    }

    // 防重入和忙碌态由 EButton 代管；这里只处理失败反馈。
    private func synchronize(_ operation: @MainActor () async throws -> Void) async {
        failed = false
        do {
            try await operation()
        } catch is CancellationError {
            return
        } catch {
            failed = true
        }
    }

    static func presentation(for phase: SyncPhase) -> (title: LocalizedStringKey, tone: EStatusTone, canSynchronize: Bool) {
        switch phase {
        case .idle: ("sync.idle", .success, true)
        case .localOnly: ("sync.localOnly", .neutral, false)
        case .syncing: ("sync.syncing", .neutral, false)
        case .waitingForRetry: ("sync.waitingForRetry", .warning, true)
        case .paused: ("sync.paused", .neutral, false)
        case .requiresAuthentication: ("sync.requiresAuthentication", .warning, false)
        case .identityChanged: ("sync.identityChanged", .warning, false)
        case .failed: ("sync.failed", .error, true)
        }
    }
}
#endif
