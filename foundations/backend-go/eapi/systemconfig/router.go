package systemconfig

import (
	"encoding/json"
	"fmt"
	"io"

	"github.com/gin-gonic/gin"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/server"
)

// RegisterAdminRoutes 注册配置中心管理端路由：
// GET /admin/system-config/groups
// GET /admin/system-config/groups/:group_key
// PATCH /admin/system-config/groups/:group_key
// PATCH /admin/system-config/groups/:group_key/fields/:field_key
func RegisterAdminRoutes(rg *gin.RouterGroup, svc *ESystemConfigService, adminMiddleware gin.HandlerFunc) {
	admin := rg.Group("/admin/system-config")
	if adminMiddleware != nil {
		admin.Use(adminMiddleware)
	}

	admin.GET("/groups", func(c *gin.Context) {
		items, err := svc.FetchGroups(c.Request.Context())
		if err != nil {
			server.WriteError(c, err, false)
			return
		}
		server.WriteOK(c, EConfigGroupListPayload{Items: items})
	})

	admin.GET("/groups/:group_key", func(c *gin.Context) {
		groupKey := c.Param("group_key")
		if len(groupKey) < 1 || len(groupKey) > maxGroupKeyLen {
			server.WriteError(c, eapierrors.Validation([]eapierrors.EFieldError{
				{Field: "group_key", Message: fmt.Sprintf("长度必须在 1 到 %d 之间", maxGroupKeyLen)},
			}), false)
			return
		}
		detail, err := svc.FetchGroup(c.Request.Context(), groupKey)
		if err != nil {
			server.WriteError(c, err, false)
			return
		}
		server.WriteOK(c, detail)
	})

	admin.PATCH("/groups/:group_key", func(c *gin.Context) {
		groupKey := c.Param("group_key")
		if len(groupKey) < 1 || len(groupKey) > maxGroupKeyLen {
			server.WriteError(c, eapierrors.Validation([]eapierrors.EFieldError{
				{Field: "group_key", Message: fmt.Sprintf("长度必须在 1 到 %d 之间", maxGroupKeyLen)},
			}), false)
			return
		}

		body, err := decodeGroupUpdateBody(c.Request.Body)
		if err != nil {
			server.WriteError(c, err, false)
			return
		}

		detail, err := svc.PatchGroupValues(c.Request.Context(), groupKey, body.Items)
		if err != nil {
			server.WriteError(c, err, false)
			return
		}
		server.WriteOK(c, detail)
	})

	admin.PATCH("/groups/:group_key/fields/:field_key", func(c *gin.Context) {
		groupKey := c.Param("group_key")
		fieldKey := c.Param("field_key")
		var pathErrs []eapierrors.EFieldError
		if len(groupKey) < 1 || len(groupKey) > maxGroupKeyLen {
			pathErrs = append(pathErrs, eapierrors.EFieldError{
				Field:   "group_key",
				Message: fmt.Sprintf("长度必须在 1 到 %d 之间", maxGroupKeyLen),
			})
		}
		if len(fieldKey) < 1 || len(fieldKey) > maxFieldKeyLen {
			pathErrs = append(pathErrs, eapierrors.EFieldError{
				Field:   "field_key",
				Message: fmt.Sprintf("长度必须在 1 到 %d 之间", maxFieldKeyLen),
			})
		}
		if len(pathErrs) > 0 {
			server.WriteError(c, eapierrors.Validation(pathErrs), false)
			return
		}

		val, err := decodeSingleFieldValue(c.Request.Body)
		if err != nil {
			server.WriteError(c, err, false)
			return
		}

		detail, err := svc.PatchGroupValues(c.Request.Context(), groupKey, []EConfigFieldChange{
			{FieldKey: fieldKey, Value: val},
		})
		if err != nil {
			server.WriteError(c, err, false)
			return
		}
		for _, item := range detail.Items {
			if item.FieldKey == fieldKey {
				server.WriteOK(c, item)
				return
			}
		}
		server.WriteError(c, eapierrors.NotFound(fmt.Sprintf("配置项 '%s.%s'", groupKey, fieldKey)), false)
	})
}

func decodeGroupUpdateBody(r io.Reader) (EConfigGroupUpdate, error) {
	dec := json.NewDecoder(r)
	dec.UseNumber()
	var body EConfigGroupUpdate
	if err := dec.Decode(&body); err != nil {
		return body, eapierrors.Validation([]eapierrors.EFieldError{
			{Field: "body", Message: "请求体 JSON 格式不正确"},
		})
	}
	if len(body.Items) < 1 || len(body.Items) > maxGroupChanges {
		return body, eapierrors.Validation([]eapierrors.EFieldError{
			{Field: "items", Message: fmt.Sprintf("条目数量必须在 1 到 %d 之间", maxGroupChanges)},
		})
	}
	for i, ch := range body.Items {
		if len(ch.FieldKey) < 1 || len(ch.FieldKey) > maxFieldKeyLen {
			return body, eapierrors.Validation([]eapierrors.EFieldError{
				{Field: fmt.Sprintf("items[%d].field_key", i), Message: fmt.Sprintf("长度必须在 1 到 %d 之间", maxFieldKeyLen)},
			})
		}
	}
	return body, nil
}

func decodeSingleFieldValue(r io.Reader) (any, error) {
	dec := json.NewDecoder(r)
	dec.UseNumber()
	var raw map[string]any
	if err := dec.Decode(&raw); err != nil {
		return nil, eapierrors.Validation([]eapierrors.EFieldError{
			{Field: "body", Message: "请求体 JSON 格式不正确"},
		})
	}
	val, exists := raw["value"]
	if !exists {
		return nil, eapierrors.Validation([]eapierrors.EFieldError{
			{Field: "value", Message: "为必填项"},
		})
	}
	return val, nil
}
