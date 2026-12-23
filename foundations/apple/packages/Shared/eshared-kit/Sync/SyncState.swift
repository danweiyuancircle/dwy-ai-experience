import Foundation

/// 同步阶段独立于网络连接与业务设备连接状态。
/// 放在共享包，让同步状态界面不必链接 ESync 和 GRDB。
public enum SyncPhase: String, Sendable {
    case idle, localOnly, syncing, waitingForRetry, paused, requiresAuthentication, identityChanged, failed
}

/// 对外只提供安全的错误代码；不包含令牌或业务正文。
public struct SyncState: Sendable, Equatable {
    public let phase: SyncPhase
    public let pendingCount: Int
    public let conflictCount: Int
    public let lastSuccessfulSync: Date?
    public let errorCode: String?

    /// 让已有同步宿主和预览使用相同的状态模型。错误码只能包含可安全展示的状态标识。
    public init(
        phase: SyncPhase,
        pendingCount: Int,
        conflictCount: Int,
        lastSuccessfulSync: Date?,
        errorCode: String?
    ) {
        self.phase = phase
        self.pendingCount = pendingCount
        self.conflictCount = conflictCount
        self.lastSuccessfulSync = lastSuccessfulSync
        self.errorCode = errorCode
    }
}
