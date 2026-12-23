import Observation

/// 控件代管的单次异步操作：执行中忽略重复触发，操作返回后复位。
/// 取消只发出协作式取消信号；操作真正返回前仍视为执行中，避免旧任务未结束又启动新任务。
/// 失败反馈由传入的操作自行处理，这里不吞并、不重试。
@MainActor
@Observable
package final class EActionTask {
    package private(set) var isRunning = false
    @ObservationIgnored private var task: Task<Void, Never>?

    package init() {}

    /// 返回是否真正启动；执行中再次调用直接忽略。
    @discardableResult
    package func run(_ operation: @escaping @MainActor () async -> Void) -> Bool {
        guard task == nil else { return false }
        isRunning = true
        task = Task { [weak self] in
            await operation()
            self?.task = nil
            self?.isRunning = false
        }
        return true
    }

    /// 控件离开界面时调用，让操作按自身的取消检查尽快结束。
    package func cancel() { task?.cancel() }
}

/// 按钮类控件的点击动作；同步动作直接执行，异步动作交给控件自己的 EActionTask。
package enum EControlAction {
    case sync(() -> Void)
    case async(@MainActor () async -> Void)

    @MainActor
    package func perform(with task: EActionTask) {
        switch self {
        case .sync(let action): action()
        case .async(let operation): task.run(operation)
        }
    }
}
