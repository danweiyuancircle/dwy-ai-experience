package dt

import (
	"regexp"
	"testing"
	"time"
)

func TestNowAndLocations(t *testing.T) {
	now := Now()
	_, offset := now.Zone()
	if offset != 8*3600 {
		t.Fatalf("expected Asia/Shanghai +8h offset, got %d", offset)
	}

	utc := UTCNow()
	if utc.Location() != time.UTC {
		t.Fatalf("expected UTC location, got %v", utc.Location())
	}
}

func TestNowStrAndToday(t *testing.T) {
	s := NowStr("")
	if !regexp.MustCompile(`^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$`).MatchString(s) {
		t.Fatalf("unexpected DefaultLayout output: %q", s)
	}

	custom := NowStr("2006/01/02")
	if !regexp.MustCompile(`^\d{4}/\d{2}/\d{2}$`).MatchString(custom) {
		t.Fatalf("unexpected custom layout output: %q", custom)
	}

	today := Today()
	if today.Hour() != 0 || today.Minute() != 0 || today.Second() != 0 || today.Nanosecond() != 0 {
		t.Fatalf("Today must truncate to midnight, got %v", today)
	}
	if TodayStr() != today.Format(DateLayout) {
		t.Fatalf("TodayStr mismatch: %q vs %q", TodayStr(), today.Format(DateLayout))
	}
}

func TestOffsetsAndTimestamp(t *testing.T) {
	ts := Timestamp()
	if ts <= 1_700_000_000 {
		t.Fatalf("unexpected timestamp: %v", ts)
	}

	if d := After(time.Hour).Sub(Now()); d < 59*time.Minute || d > 61*time.Minute {
		t.Fatalf("After(1h) delta out of range: %v", d)
	}
	if d := Now().Sub(Before(time.Hour)); d < 59*time.Minute || d > 61*time.Minute {
		t.Fatalf("Before(1h) delta out of range: %v", d)
	}
	if d := UTCAfter(10 * time.Minute).Sub(UTCNow()); d < 9*time.Minute || d > 11*time.Minute {
		t.Fatalf("UTCAfter delta out of range: %v", d)
	}
	if d := UTCNow().Sub(UTCBefore(10 * time.Minute)); d < 9*time.Minute || d > 11*time.Minute {
		t.Fatalf("UTCBefore delta out of range: %v", d)
	}
}
