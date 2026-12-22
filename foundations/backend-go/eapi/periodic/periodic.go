package periodic

import (
	"context"
	"errors"
	"time"
)

// ErrInvalidInterval 表示周期任务间隔非正数。
var ErrInvalidInterval = errors.New("periodic: interval must be positive")

// EPeriodicOptions 定义固定延迟周期循环的可选行为。
type EPeriodicOptions struct {
	// Interval 为每次回调结束到下次执行之间的等待时长，必须 > 0。
	Interval time.Duration
	// RunImmediately 为 true 时立即执行首次回调；为 false 时先等待一个 Interval。
	RunImmediately bool
}

// Run 按固定延迟（Fixed-Delay）串行执行 fn，直至 ctx 取消或 fn 返回非 nil 错误。
// Interval <= 0 时立即返回 ErrInvalidInterval 且不调用 fn。
// 取消或回调返回错误均原样向上传播；不提供跨进程锁，生命周期由调用方通过 ctx 控制。
func Run(ctx context.Context, opts EPeriodicOptions, fn func(context.Context) error) error {
	if opts.Interval <= 0 {
		return ErrInvalidInterval
	}
	if fn == nil {
		return errors.New("periodic: callback must not be nil")
	}

	if !opts.RunImmediately {
		if err := wait(ctx, opts.Interval); err != nil {
			return err
		}
	}

	for {
		if err := ctx.Err(); err != nil {
			return err
		}
		if err := fn(ctx); err != nil {
			return err
		}
		if err := wait(ctx, opts.Interval); err != nil {
			return err
		}
	}
}

func wait(ctx context.Context, d time.Duration) error {
	timer := time.NewTimer(d)
	defer timer.Stop()
	select {
	case <-ctx.Done():
		return ctx.Err()
	case <-timer.C:
		return nil
	}
}
