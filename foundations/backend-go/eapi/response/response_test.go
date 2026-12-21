package response_test

import (
	"encoding/json"
	"math"
	"testing"
	"time"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/response"
)

func TestConstants(t *testing.T) {
	if response.CodeSuccess != "SUCCESS" {
		t.Fatalf("CodeSuccess = %q, want SUCCESS", response.CodeSuccess)
	}
	if response.DefaultMessage != "success" {
		t.Fatalf("DefaultMessage = %q, want success", response.DefaultMessage)
	}
	if response.DefaultPageSize != 20 {
		t.Fatalf("DefaultPageSize = %d, want 20", response.DefaultPageSize)
	}
	if response.DefaultMaxPageSize != 100 {
		t.Fatalf("DefaultMaxPageSize = %d, want 100", response.DefaultMaxPageSize)
	}
}

func TestOKAndJSONEnvelope(t *testing.T) {
	before := time.Now().Unix()
	res := response.OK(map[string]string{"name": "alice"})
	after := time.Now().Unix()

	if res.Code != response.CodeSuccess {
		t.Fatalf("Code = %q, want SUCCESS", res.Code)
	}
	if res.Message != response.DefaultMessage {
		t.Fatalf("Message = %q, want success", res.Message)
	}
	if res.Timestamp < before || res.Timestamp > after {
		t.Fatalf("Timestamp = %d, want between %d and %d", res.Timestamp, before, after)
	}

	raw, err := json.Marshal(res)
	if err != nil {
		t.Fatalf("json.Marshal failed: %v", err)
	}

	var decoded map[string]any
	if err := json.Unmarshal(raw, &decoded); err != nil {
		t.Fatalf("json.Unmarshal failed: %v", err)
	}
	for _, key := range []string{"code", "message", "data", "timestamp"} {
		if _, exists := decoded[key]; !exists {
			t.Fatalf("missing JSON field %q in %s", key, string(raw))
		}
	}
	if len(decoded) != 4 {
		t.Fatalf("unexpected extra JSON fields in %s", string(raw))
	}

	custom := response.OK(42, "创建成功")
	if custom.Message != "创建成功" || custom.Data != 42 {
		t.Fatalf("custom OK = %+v, want Message=创建成功 Data=42", custom)
	}

	emptyMsg := response.OK("ok", "")
	if emptyMsg.Message != response.DefaultMessage {
		t.Fatalf("empty custom message = %q, want %q", emptyMsg.Message, response.DefaultMessage)
	}
}

func TestPageAndNilSliceNormalization(t *testing.T) {
	type item struct {
		ID int `json:"id"`
	}

	t.Run("nil items serializes as empty JSON array", func(t *testing.T) {
		var nilItems []item
		res := response.Page(nilItems, 0, 1, 20)

		if res.Code != response.CodeSuccess || res.Message != response.DefaultMessage {
			t.Fatalf("unexpected envelope: %+v", res)
		}
		if res.Data.Items == nil {
			t.Fatalf("Items should be normalized to non-nil empty slice")
		}

		raw, err := json.Marshal(res)
		if err != nil {
			t.Fatalf("json.Marshal failed: %v", err)
		}

		var envelope struct {
			Code      string          `json:"code"`
			Message   string          `json:"message"`
			Data      json.RawMessage `json:"data"`
			Timestamp int64           `json:"timestamp"`
		}
		if err := json.Unmarshal(raw, &envelope); err != nil {
			t.Fatalf("json.Unmarshal envelope failed: %v", err)
		}

		wantData := `{"items":[],"total":0,"page":1,"page_size":20}`
		if string(envelope.Data) != wantData {
			t.Fatalf("page data JSON = %s, want %s", string(envelope.Data), wantData)
		}
	})

	t.Run("non-empty items with custom message", func(t *testing.T) {
		res := response.Page([]item{{ID: 1}, {ID: 2}}, 25, 2, 10, "查询成功")
		if res.Message != "查询成功" {
			t.Fatalf("Message = %q, want 查询成功", res.Message)
		}
		if len(res.Data.Items) != 2 || res.Data.Total != 25 || res.Data.Page != 2 || res.Data.PageSize != 10 {
			t.Fatalf("unexpected PageData: %+v", res.Data)
		}
	})
}

func TestErrorEnvelope(t *testing.T) {
	before := time.Now().Unix()
	res := response.Error("VALIDATION_ERROR", "请求参数校验失败", map[string]any{"errors": []string{}})
	after := time.Now().Unix()

	if res.Code != "VALIDATION_ERROR" || res.Message != "请求参数校验失败" {
		t.Fatalf("unexpected Error response: %+v", res)
	}
	if res.Timestamp < before || res.Timestamp > after {
		t.Fatalf("Timestamp = %d, want between %d and %d", res.Timestamp, before, after)
	}

	raw, err := json.Marshal(res)
	if err != nil {
		t.Fatalf("json.Marshal failed: %v", err)
	}
	var decoded map[string]any
	if err := json.Unmarshal(raw, &decoded); err != nil {
		t.Fatalf("json.Unmarshal failed: %v", err)
	}
	if decoded["code"] != "VALIDATION_ERROR" || decoded["message"] != "请求参数校验失败" {
		t.Fatalf("unexpected decoded JSON: %s", string(raw))
	}
}

func TestPaginationBoundaries(t *testing.T) {
	tests := []struct {
		name        string
		page        int
		pageSize    int
		maxPageSize int
		wantPage    int
		wantSize    int
		wantOffset  int
		wantLimit   int
	}{
		{"normal", 2, 15, 100, 2, 15, 15, 15},
		{"zero values", 0, 0, 0, 1, 20, 0, 20},
		{"negative values", -5, -10, -1, 1, 20, 0, 20},
		{"exceed default max", 3, 500, 0, 3, 100, 200, 100},
		{"exceed custom max", 4, 80, 50, 4, 50, 150, 50},
		{"default pageSize clamped by small custom max", 1, 0, 10, 1, 10, 0, 10},
		{"first page", 1, 20, 100, 1, 20, 0, 20},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			p := response.NewPagination(tt.page, tt.pageSize, tt.maxPageSize)
			if p.Page != tt.wantPage || p.PageSize != tt.wantSize {
				t.Fatalf("NewPagination(%d,%d,%d) = %+v, want Page=%d PageSize=%d",
					tt.page, tt.pageSize, tt.maxPageSize, p, tt.wantPage, tt.wantSize)
			}
			if p.Offset() != tt.wantOffset {
				t.Fatalf("Offset() = %d, want %d", p.Offset(), tt.wantOffset)
			}
			if p.Limit() != tt.wantLimit {
				t.Fatalf("Limit() = %d, want %d", p.Limit(), tt.wantLimit)
			}
		})
	}
}

func TestPaginationZeroStructDefenseAndJSONTags(t *testing.T) {
	zero := response.EPagination{}
	if zero.Offset() != 0 {
		t.Fatalf("zero EPagination.Offset() = %d, want 0", zero.Offset())
	}
	if zero.Limit() != 0 {
		t.Fatalf("zero EPagination.Limit() = %d, want 0", zero.Limit())
	}

	neg := response.EPagination{Page: -3, PageSize: -10}
	if neg.Offset() != 0 {
		t.Fatalf("negative EPagination.Offset() = %d, want 0", neg.Offset())
	}
	if neg.Limit() != 0 {
		t.Fatalf("negative EPagination.Limit() = %d, want 0", neg.Limit())
	}

	huge := response.NewPagination(math.MaxInt, 100, 100)
	if huge.Offset() != math.MaxInt {
		t.Fatalf("overflowed EPagination.Offset() = %d, want %d", huge.Offset(), math.MaxInt)
	}

	raw, err := json.Marshal(response.EPagination{Page: 2, PageSize: 30})
	if err != nil {
		t.Fatalf("json.Marshal EPagination failed: %v", err)
	}
	want := `{"page":2,"page_size":30}`
	if string(raw) != want {
		t.Fatalf("EPagination JSON = %s, want %s", string(raw), want)
	}
}
