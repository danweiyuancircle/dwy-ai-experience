package tasks

import (
	"github.com/gin-gonic/gin"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/server"
)

type createTaskRequest struct {
	TaskType string         `json:"task_type" binding:"required,min=1,max=50"`
	Params   map[string]any `json:"params"`
}

type listTasksQuery struct {
	Page     int    `form:"page"`
	PageSize int    `form:"page_size"`
	Status   string `form:"status"`
	TaskType string `form:"task_type"`
}

// RegisterRoutes 在 rg 上挂载任务管理路由：
// POST /tasks、GET /tasks/:task_id、GET /tasks、POST /tasks/:task_id/cancel、POST /tasks/:task_id/retry。
func RegisterRoutes(rg *gin.RouterGroup, svc *ETaskService, isDev ...bool) {
	dev := len(isDev) > 0 && isDev[0]
	group := rg.Group("/tasks")

	group.POST("", func(c *gin.Context) {
		req, err := server.BindJSON[createTaskRequest](c)
		if err != nil {
			server.WriteError(c, err, dev)
			return
		}
		task, err := svc.Create(c.Request.Context(), req.TaskType, req.Params)
		if err != nil {
			server.WriteError(c, err, dev)
			return
		}
		server.WriteOK(c, task.ToView())
	})

	group.GET("/:task_id", func(c *gin.Context) {
		task, err := svc.Get(c.Request.Context(), c.Param("task_id"))
		if err != nil {
			server.WriteError(c, err, dev)
			return
		}
		server.WriteOK(c, task.ToView())
	})

	group.GET("", func(c *gin.Context) {
		q, err := server.BindQuery[listTasksQuery](c)
		if err != nil {
			server.WriteError(c, err, dev)
			return
		}
		items, total, pag, err := svc.List(c.Request.Context(), EListTasksFilter{
			Page:     q.Page,
			PageSize: q.PageSize,
			Status:   ETaskStatus(q.Status),
			TaskType: q.TaskType,
		})
		if err != nil {
			server.WriteError(c, err, dev)
			return
		}
		views := make([]ETaskView, 0, len(items))
		for i := range items {
			views = append(views, items[i].ToView())
		}
		server.WritePage(c, views, total, pag.Page, pag.PageSize)
	})

	group.POST("/:task_id/cancel", func(c *gin.Context) {
		task, err := svc.Cancel(c.Request.Context(), c.Param("task_id"))
		if err != nil {
			server.WriteError(c, err, dev)
			return
		}
		server.WriteOK(c, task.ToView())
	})

	group.POST("/:task_id/retry", func(c *gin.Context) {
		task, err := svc.Retry(c.Request.Context(), c.Param("task_id"))
		if err != nil {
			server.WriteError(c, err, dev)
			return
		}
		server.WriteOK(c, task.ToView())
	})
}
