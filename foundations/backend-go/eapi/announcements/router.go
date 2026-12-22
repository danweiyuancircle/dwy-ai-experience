package announcements

import (
	"encoding/json"
	"net/http"
	"strconv"

	"github.com/gin-gonic/gin"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/server"
)

type createAnnouncementRequest struct {
	Title       string        `json:"title"`
	Content     string        `json:"content"`
	Level       string        `json:"level"`
	PublishedAt *flexibleTime `json:"published_at"`
	ExpiredAt   *flexibleTime `json:"expired_at"`
}

type updateAnnouncementRequest struct {
	Title       *string       `json:"title"`
	Content     *string       `json:"content"`
	Level       *string       `json:"level"`
	PublishedAt *flexibleTime `json:"published_at"`
	ExpiredAt   *flexibleTime `json:"expired_at"`
	IsActive    *bool         `json:"is_active"`
}

// RegisterPublicRoutes 注册公开公告查询接口（GET /announcements）。
func RegisterPublicRoutes(rg *gin.RouterGroup, svc *EAnnouncementService, cfg EAnnouncementConfig) {
	rg.GET("/announcements", func(c *gin.Context) {
		rows, err := svc.ListActive(c.Request.Context(), cfg)
		if err != nil {
			server.WriteError(c, err, false)
			return
		}
		items := make([]EAnnouncementResponse, 0, len(rows))
		for _, r := range rows {
			items = append(items, toPublicResponse(r))
		}
		server.WriteOK(c, items)
	})
}

// RegisterAdminRoutes 注册管理端公告 CRUD 接口：
// GET/POST /admin/announcements、PATCH/DELETE /admin/announcements/:uuid。
func RegisterAdminRoutes(rg *gin.RouterGroup, svc *EAnnouncementService, adminMiddleware gin.HandlerFunc) {
	admin := rg.Group("/admin/announcements")
	if adminMiddleware != nil {
		admin.Use(adminMiddleware)
	}

	admin.GET("", func(c *gin.Context) {
		page, pageSize, err := parseAdminPagination(c)
		if err != nil {
			server.WriteError(c, err, false)
			return
		}
		rows, total, err := svc.ListAll(c.Request.Context(), page, pageSize)
		if err != nil {
			server.WriteError(c, err, false)
			return
		}
		items := make([]EAnnouncementAdminResponse, 0, len(rows))
		for _, r := range rows {
			items = append(items, toAdminResponse(r))
		}
		server.WritePage(c, items, total, page, pageSize)
	})

	admin.POST("", func(c *gin.Context) {
		var body createAnnouncementRequest
		if err := json.NewDecoder(c.Request.Body).Decode(&body); err != nil {
			server.WriteError(c, eapierrors.Validation([]eapierrors.EFieldError{
				{Field: "body", Message: "请求体 JSON 格式不正确"},
			}), false)
			return
		}
		var fieldErrs []eapierrors.EFieldError
		if body.PublishedAt == nil {
			fieldErrs = append(fieldErrs, eapierrors.EFieldError{Field: "published_at", Message: "为必填项"})
		}
		if body.ExpiredAt == nil {
			fieldErrs = append(fieldErrs, eapierrors.EFieldError{Field: "expired_at", Message: "为必填项"})
		}
		if len(fieldErrs) > 0 {
			server.WriteError(c, eapierrors.Validation(fieldErrs), false)
			return
		}

		ann, err := svc.Create(c.Request.Context(), EAnnouncementCreateInput{
			Title:       body.Title,
			Content:     body.Content,
			Level:       body.Level,
			PublishedAt: body.PublishedAt.Time,
			ExpiredAt:   body.ExpiredAt.Time,
		})
		if err != nil {
			server.WriteError(c, err, false)
			return
		}
		server.WriteCreated(c, toAdminResponse(*ann))
	})

	admin.PATCH("/:uuid", func(c *gin.Context) {
		annUUID := c.Param("uuid")
		if len(annUUID) < 1 || len(annUUID) > maxUUIDLength {
			server.WriteError(c, eapierrors.Validation([]eapierrors.EFieldError{
				{Field: "uuid", Message: "公告 uuid 长度必须在 1 到 36 之间"},
			}), false)
			return
		}

		var body updateAnnouncementRequest
		if err := json.NewDecoder(c.Request.Body).Decode(&body); err != nil {
			server.WriteError(c, eapierrors.Validation([]eapierrors.EFieldError{
				{Field: "body", Message: "请求体 JSON 格式不正确"},
			}), false)
			return
		}

		input := EAnnouncementUpdateInput{
			Title:    body.Title,
			Content:  body.Content,
			Level:    body.Level,
			IsActive: body.IsActive,
		}
		if body.PublishedAt != nil {
			t := body.PublishedAt.Time
			input.PublishedAt = &t
		}
		if body.ExpiredAt != nil {
			t := body.ExpiredAt.Time
			input.ExpiredAt = &t
		}

		ann, err := svc.Update(c.Request.Context(), annUUID, input)
		if err != nil {
			server.WriteError(c, err, false)
			return
		}
		server.WriteOK(c, toAdminResponse(*ann))
	})

	admin.DELETE("/:uuid", func(c *gin.Context) {
		annUUID := c.Param("uuid")
		if len(annUUID) < 1 || len(annUUID) > maxUUIDLength {
			server.WriteError(c, eapierrors.Validation([]eapierrors.EFieldError{
				{Field: "uuid", Message: "公告 uuid 长度必须在 1 到 36 之间"},
			}), false)
			return
		}
		if err := svc.Delete(c.Request.Context(), annUUID); err != nil {
			server.WriteError(c, err, false)
			return
		}
		c.Status(http.StatusNoContent)
	})
}

func parseAdminPagination(c *gin.Context) (int, int, error) {
	page := 1
	pageSize := DefaultAdminPageSize
	var errs []eapierrors.EFieldError

	if raw := c.Query("page"); raw != "" {
		v, err := strconv.Atoi(raw)
		if err != nil || v < 1 {
			errs = append(errs, eapierrors.EFieldError{Field: "page", Message: "必须大于或等于 1"})
		} else {
			page = v
		}
	}
	if raw := c.Query("page_size"); raw != "" {
		v, err := strconv.Atoi(raw)
		if err != nil || v < 1 || v > 100 {
			errs = append(errs, eapierrors.EFieldError{Field: "page_size", Message: "必须在 1 到 100 之间"})
		} else {
			pageSize = v
		}
	}
	if len(errs) > 0 {
		return 0, 0, eapierrors.Validation(errs)
	}
	return page, pageSize, nil
}

func toPublicResponse(a EAnnouncement) EAnnouncementResponse {
	return EAnnouncementResponse{
		UUID:        a.UUID,
		Title:       a.Title,
		Content:     a.Content,
		Level:       a.Level,
		PublishedAt: a.PublishedAt,
		ExpiredAt:   a.ExpiredAt,
	}
}

func toAdminResponse(a EAnnouncement) EAnnouncementAdminResponse {
	return EAnnouncementAdminResponse{
		UUID:        a.UUID,
		Title:       a.Title,
		Content:     a.Content,
		Level:       a.Level,
		PublishedAt: a.PublishedAt,
		ExpiredAt:   a.ExpiredAt,
		IsActive:    a.IsActive,
		CreatedAt:   a.CreatedAt,
	}
}
