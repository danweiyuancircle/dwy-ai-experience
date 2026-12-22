package periodic

import (
	"context"
	"errors"
	"sync/atomic"
	"testing"
	"time"
)

func TestRunInvalidIntervalNeverInvokesCallback(t *testing.T) {
	called := false
	for _, iv := range []time.Duration{0, -time.Millisecond, -time.Second} {
		err := Run(context.Background(), EPeriodicOptions{Interval: iv, RunImmediately: true}, func(context.Context) error {
			called = true
			return nil
		})
		if !errors.Is(err, ErrInvalidInterval) {
			t.Fatalf("interval=%v: expected ErrInvalidInterval, got %v", iv, err)
		}
	}
	if called {
		t.Fatal("callback must not be invoked on invalid interval")
	}
}

func TestRunFixedDelayAndCancel(t *testing.T) {
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()

	var count atomic.Int32
	err := Run(ctx, EPeriodicOptions{Interval: 15 * time.Millisecond, RunImmediately: true}, func(context.Context) error {
		if count.Add(1) >= 3 {
			cancel()
		}
		return nil
	})
	if !errors.Is(err, context.Canceled) {
		t.Fatalf("expected context.Canceled, got %v", err)
	}
	if count.Load() != 3 {
		t.Fatalf("expected 3 runs, got %d", count.Load())
	}
}

func TestRunDelayedStartAndErrorPropagation(t *testing.T) {
	sentinel := errors.New("boom")
	start := time.Now()
	err := Run(context.Background(), EPeriodicOptions{Interval: 25 * time.Millisecond, RunImmediately: false}, func(context.Context) error {
		return sentinel
	})
	if !errors.Is(err, sentinel) {
		t.Fatalf("expected sentinel error, got %v", err)
	}
	if time.Since(start) < 20*time.Millisecond {
		t.Fatalf("expected delayed first run, elapsed=%v", time.Since(start))
	}
}
