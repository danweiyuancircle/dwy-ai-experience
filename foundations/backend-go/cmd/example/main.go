package main

import (
	"context"
	"encoding/json"
	stderrors "errors"
	"fmt"
	"log"
	"os"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/redis/go-redis/v9"
	"gorm.io/gorm"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/cache"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/config"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/database"
	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/logger"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/response"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/security"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/server"
)

const (
	defaultSQLiteMemoryDSN = ":memory:"
	itemCacheTTL           = 5 * time.Minute
	cacheInitTimeout       = 5 * time.Second
	codeUsernameExists     = "USERNAME_EXISTS"
)

// exampleConfig 扩展 EBaseConfig，强制校验 JWT_SECRET 长度。
type exampleConfig struct {
	config.EBaseConfig
}

// Validate 在基础配置校验之外强制要求配置长度至少为 MinJWTSecretLen 的 JWT_SECRET。
func (c *exampleConfig) Validate() error {
	if err := c.EBaseConfig.Validate(); err != nil {
		return err
	}
	if len(c.JWTSecret) < security.MinJWTSecretLen {
		return fmt.Errorf("JWT_SECRET must be set and at least %d bytes long (e.g. export JWT_SECRET=$(openssl rand -hex 32))", security.MinJWTSecretLen)
	}
	return nil
}

// User 表示示例服务中的注册用户模型，PasswordHash 不参与 JSON 序列化。
type User struct {
	ID           uint   `gorm:"primaryKey" json:"id"`
	Username     string `gorm:"size:64;uniqueIndex;not null" json:"username"`
	PasswordHash string `gorm:"size:128;not null" json:"-"`
	database.ETimestamps
}

// Item 表示归属于指定用户的示例业务条目模型。
type Item struct {
	ID          uint   `gorm:"primaryKey" json:"id"`
	OwnerID     uint   `gorm:"index;not null" json:"owner_id"`
	Title       string `gorm:"size:120;not null" json:"title"`
	Description string `gorm:"type:text" json:"description"`
	database.ETimestamps
}

type registerRequest struct {
	Username string `json:"username" binding:"required,min=3,max=64"`
	Password string `json:"password" binding:"required,min=6,max=72"`
}

type loginRequest struct {
	Username string `json:"username" binding:"required"`
	Password string `json:"password" binding:"required"`
}

type refreshRequest struct {
	RefreshToken string `json:"refresh_token" binding:"required"`
}

type createItemRequest struct {
	Title       string `json:"title" binding:"required,min=1,max=120"`
	Description string `json:"description" binding:"max=2000"`
}

type listItemsQuery struct {
	Page     int `form:"page"`
	PageSize int `form:"page_size"`
}

type userResponse struct {
	ID        uint      `json:"id"`
	Username  string    `json:"username"`
	CreatedAt time.Time `json:"created_at"`
}

type app struct {
	cfg    exampleConfig
	logger *logger.ELogger
	db     *database.EDatabase
	cache  *cache.ECache
	jwtMgr *security.EJWTManager
	srv    *server.EServer
}

// newApp 完成日志、数据库、可选 Redis 缓存、JWT 与 HTTP 服务的完整装配。
// 当中途初始化失败时会自动释放已打开的资源。
func newApp(cfg exampleConfig) (*app, error) {
	el, err := logger.New(logger.ELogOptions{
		Environment: cfg.Environment,
		Level:       cfg.LogLevel,
		FilePath:    cfg.LogFile,
	})
	if err != nil {
		return nil, fmt.Errorf("init logger: %w", err)
	}

	dsn := strings.TrimSpace(cfg.DatabaseURL)
	if dsn == "" {
		dsn = defaultSQLiteMemoryDSN
	}

	db, err := database.Open(database.EDBConfig{
		DSN:    dsn,
		Logger: el.Slog(),
	})
	if err != nil {
		_ = el.Close()
		return nil, fmt.Errorf("open database: %w", err)
	}

	if err := db.DB().AutoMigrate(&User{}, &Item{}); err != nil {
		_ = db.Close()
		_ = el.Close()
		return nil, fmt.Errorf("auto migrate: %w", err)
	}

	var ec *cache.ECache
	if redisURL := strings.TrimSpace(cfg.RedisURL); redisURL != "" {
		ctx, cancel := context.WithTimeout(context.Background(), cacheInitTimeout)
		ec, err = cache.Open(ctx, cache.ECacheConfig{URL: redisURL})
		cancel()
		if err != nil {
			_ = db.Close()
			_ = el.Close()
			return nil, fmt.Errorf("open cache: %w", err)
		}
	}

	jwtMgr, err := security.NewJWTManager(security.EJWTConfig{
		Secret: cfg.JWTSecret,
		Issuer: cfg.AppName,
	})
	if err != nil {
		if ec != nil {
			_ = ec.Close()
		}
		_ = db.Close()
		_ = el.Close()
		return nil, fmt.Errorf("init jwt manager: %w", err)
	}

	srv := server.New(server.EServerOptions{
		Environment: cfg.Environment,
		Addr:        cfg.Addr(),
		Logger:      el.Slog(),
	})

	a := &app{
		cfg:    cfg,
		logger: el,
		db:     db,
		cache:  ec,
		jwtMgr: jwtMgr,
		srv:    srv,
	}
	a.registerRoutes()
	return a, nil
}

// Close 按依赖逆序释放 Cache、Database 与 Logger 资源。
func (a *app) Close() error {
	var errs []error
	if a.cache != nil {
		if err := a.cache.Close(); err != nil {
			errs = append(errs, err)
		}
	}
	if a.db != nil {
		if err := a.db.Close(); err != nil {
			errs = append(errs, err)
		}
	}
	if a.logger != nil {
		if err := a.logger.Close(); err != nil {
			errs = append(errs, err)
		}
	}
	return stderrors.Join(errs...)
}

func (a *app) registerRoutes() {
	v1 := a.srv.Engine().Group("/api/v1")

	auth := v1.Group("/auth")
	auth.POST("/register", a.srv.Handle(a.handleRegister))
	auth.POST("/login", a.srv.Handle(a.handleLogin))
	auth.POST("/refresh", a.srv.Handle(a.handleRefresh))

	items := v1.Group("/items", server.AuthMiddleware(a.jwtMgr))
	items.POST("", a.srv.Handle(a.handleCreateItem))
	items.GET("", a.srv.Handle(a.handleListItems))
	items.GET("/:id", a.srv.Handle(a.handleGetItem))
	items.DELETE("/:id", a.srv.Handle(a.handleDeleteItem))
}

func (a *app) handleRegister(c *gin.Context) error {
	req, err := server.BindJSON[registerRequest](c)
	if err != nil {
		return err
	}

	username := strings.TrimSpace(req.Username)
	if len(username) < 3 {
		return eapierrors.Validation([]eapierrors.EFieldError{
			{Field: "username", Message: "不能小于 3"},
		})
	}

	var count int64
	if err := a.db.DB().WithContext(c.Request.Context()).
		Model(&User{}).
		Where("username = ?", username).
		Count(&count).Error; err != nil {
		return eapierrors.Internal(err)
	}
	if count > 0 {
		return eapierrors.Business(codeUsernameExists, "用户名已存在")
	}

	hash, err := security.HashPassword(req.Password)
	if err != nil {
		return eapierrors.Validation([]eapierrors.EFieldError{
			{Field: "password", Message: err.Error()},
		})
	}

	user := User{
		Username:     username,
		PasswordHash: hash,
	}
	if err := a.db.DB().WithContext(c.Request.Context()).Create(&user).Error; err != nil {
		if stderrors.Is(err, gorm.ErrDuplicatedKey) || isUniqueConstraintErr(err) {
			return eapierrors.Business(codeUsernameExists, "用户名已存在")
		}
		return eapierrors.Internal(err)
	}

	server.WriteCreated(c, userResponse{
		ID:        user.ID,
		Username:  user.Username,
		CreatedAt: user.CreatedAt,
	})
	return nil
}

func (a *app) handleLogin(c *gin.Context) error {
	req, err := server.BindJSON[loginRequest](c)
	if err != nil {
		return err
	}

	var user User
	err = a.db.DB().WithContext(c.Request.Context()).
		Where("username = ?", strings.TrimSpace(req.Username)).
		First(&user).Error
	if err != nil {
		if stderrors.Is(err, gorm.ErrRecordNotFound) {
			return eapierrors.Unauthorized("用户名或密码错误")
		}
		return eapierrors.Internal(err)
	}

	if !security.VerifyPassword(req.Password, user.PasswordHash) {
		return eapierrors.Unauthorized("用户名或密码错误")
	}

	subject := strconv.FormatUint(uint64(user.ID), 10)
	accessToken, err := a.jwtMgr.SignAccess(subject, map[string]any{"username": user.Username})
	if err != nil {
		return eapierrors.Internal(err)
	}
	refreshToken, err := a.jwtMgr.SignRefresh(subject)
	if err != nil {
		return eapierrors.Internal(err)
	}

	server.WriteOK(c, map[string]string{
		"access_token":  accessToken,
		"refresh_token": refreshToken,
	})
	return nil
}

func (a *app) handleRefresh(c *gin.Context) error {
	req, err := server.BindJSON[refreshRequest](c)
	if err != nil {
		return err
	}

	claims, err := a.jwtMgr.Verify(req.RefreshToken, security.TokenTypeRefresh)
	if err != nil {
		if stderrors.Is(err, security.ErrExpiredToken) {
			return eapierrors.Unauthorized("刷新令牌已过期，请重新登录")
		}
		return eapierrors.Unauthorized("无效的刷新令牌")
	}

	userID, err := strconv.ParseUint(claims.Subject, 10, 64)
	if err != nil || userID == 0 {
		return eapierrors.Unauthorized("无效的刷新令牌")
	}

	var user User
	if err := a.db.DB().WithContext(c.Request.Context()).First(&user, uint(userID)).Error; err != nil {
		if stderrors.Is(err, gorm.ErrRecordNotFound) {
			return eapierrors.Unauthorized("用户不存在")
		}
		return eapierrors.Internal(err)
	}

	accessToken, err := a.jwtMgr.SignAccess(claims.Subject, map[string]any{"username": user.Username})
	if err != nil {
		return eapierrors.Internal(err)
	}

	server.WriteOK(c, map[string]string{
		"access_token": accessToken,
	})
	return nil
}

func (a *app) handleCreateItem(c *gin.Context) error {
	userID, err := currentUserID(c)
	if err != nil {
		return err
	}

	req, err := server.BindJSON[createItemRequest](c)
	if err != nil {
		return err
	}

	title := strings.TrimSpace(req.Title)
	if title == "" {
		return eapierrors.Validation([]eapierrors.EFieldError{
			{Field: "title", Message: "为必填项"},
		})
	}

	item := Item{
		OwnerID:     userID,
		Title:       title,
		Description: strings.TrimSpace(req.Description),
	}
	if err := a.db.DB().WithContext(c.Request.Context()).Create(&item).Error; err != nil {
		return eapierrors.Internal(err)
	}

	a.evictItemCache(c.Request.Context(), item.ID)
	server.WriteCreated(c, item)
	return nil
}

func (a *app) handleListItems(c *gin.Context) error {
	userID, err := currentUserID(c)
	if err != nil {
		return err
	}

	q, err := server.BindQuery[listItemsQuery](c)
	if err != nil {
		return err
	}
	pg := response.NewPagination(q.Page, q.PageSize, response.DefaultMaxPageSize)

	base := a.db.DB().WithContext(c.Request.Context()).Model(&Item{}).Where("owner_id = ?", userID)

	var total int64
	if err := base.Count(&total).Error; err != nil {
		return eapierrors.Internal(err)
	}

	var items []Item
	if err := base.Order("id DESC").Offset(pg.Offset()).Limit(pg.Limit()).Find(&items).Error; err != nil {
		return eapierrors.Internal(err)
	}

	server.WritePage(c, items, total, pg.Page, pg.PageSize)
	return nil
}

func (a *app) handleGetItem(c *gin.Context) error {
	userID, err := currentUserID(c)
	if err != nil {
		return err
	}

	itemID, err := parseUintParam(c, "id")
	if err != nil {
		return err
	}

	ctx := c.Request.Context()
	item, hit := a.getItemFromCache(ctx, itemID)
	if !hit {
		if err := a.db.DB().WithContext(ctx).First(&item, itemID).Error; err != nil {
			if stderrors.Is(err, gorm.ErrRecordNotFound) {
				return eapierrors.NotFound("条目")
			}
			return eapierrors.Internal(err)
		}
	}

	if item.OwnerID != userID {
		return eapierrors.Forbidden("无权访问该条目")
	}
	if !hit {
		a.setItemCache(ctx, item)
	}

	server.WriteOK(c, item)
	return nil
}

func (a *app) handleDeleteItem(c *gin.Context) error {
	userID, err := currentUserID(c)
	if err != nil {
		return err
	}

	itemID, err := parseUintParam(c, "id")
	if err != nil {
		return err
	}

	ctx := c.Request.Context()
	var item Item
	if err := a.db.DB().WithContext(ctx).First(&item, itemID).Error; err != nil {
		if stderrors.Is(err, gorm.ErrRecordNotFound) {
			return eapierrors.NotFound("条目")
		}
		return eapierrors.Internal(err)
	}

	if item.OwnerID != userID {
		return eapierrors.Forbidden("无权删除该条目")
	}

	if err := a.db.DB().WithContext(ctx).Delete(&item).Error; err != nil {
		return eapierrors.Internal(err)
	}

	a.evictItemCache(ctx, itemID)
	server.WriteOK(c, map[string]uint{"id": itemID}, "删除成功")
	return nil
}

func (a *app) getItemFromCache(ctx context.Context, id uint) (Item, bool) {
	if a.cache == nil {
		return Item{}, false
	}
	raw, err := a.cache.Client().Get(ctx, itemCacheKey(id)).Bytes()
	if err != nil {
		if !stderrors.Is(err, redis.Nil) {
			a.logger.Slog().Warn("read item cache failed", "item_id", id, "error", err)
		}
		return Item{}, false
	}
	var item Item
	if err := json.Unmarshal(raw, &item); err != nil {
		a.logger.Slog().Warn("unmarshal item cache failed", "item_id", id, "error", err)
		return Item{}, false
	}
	return item, true
}

func (a *app) setItemCache(ctx context.Context, item Item) {
	if a.cache == nil {
		return
	}
	raw, err := json.Marshal(item)
	if err != nil {
		a.logger.Slog().Warn("marshal item cache failed", "item_id", item.ID, "error", err)
		return
	}
	if err := a.cache.Client().Set(ctx, itemCacheKey(item.ID), raw, itemCacheTTL).Err(); err != nil {
		a.logger.Slog().Warn("write item cache failed", "item_id", item.ID, "error", err)
	}
}

func (a *app) evictItemCache(ctx context.Context, id uint) {
	if a.cache == nil {
		return
	}
	if err := a.cache.Client().Del(ctx, itemCacheKey(id)).Err(); err != nil {
		a.logger.Slog().Warn("evict item cache failed", "item_id", id, "error", err)
	}
}

func itemCacheKey(id uint) string {
	return fmt.Sprintf("example:item:%d", id)
}

func currentUserID(c *gin.Context) (uint, error) {
	claims, ok := server.ClaimsFromContext(c)
	if !ok {
		return 0, eapierrors.Unauthorized("认证失败")
	}
	id, err := strconv.ParseUint(claims.Subject, 10, 64)
	if err != nil || id == 0 {
		return 0, eapierrors.Unauthorized("认证失败")
	}
	return uint(id), nil
}

func parseUintParam(c *gin.Context, name string) (uint, error) {
	raw := c.Param(name)
	id, err := strconv.ParseUint(raw, 10, 64)
	if err != nil || id == 0 {
		return 0, eapierrors.Validation([]eapierrors.EFieldError{
			{Field: name, Message: "必须为正整数"},
		})
	}
	return uint(id), nil
}

func isUniqueConstraintErr(err error) bool {
	msg := strings.ToLower(err.Error())
	return strings.Contains(msg, "unique constraint") || strings.Contains(msg, "duplicate key")
}

func run() error {
	cfg, err := config.Load[exampleConfig](config.WithEnvFile(".env"))
	if err != nil {
		return fmt.Errorf("load config failed: %w", err)
	}

	a, err := newApp(cfg)
	if err != nil {
		return fmt.Errorf("init app failed: %w", err)
	}
	defer func() {
		if err := a.Close(); err != nil {
			fmt.Fprintf(os.Stderr, "close app resources failed: %v\n", err)
		}
	}()

	if err := a.srv.RunWithSignals(); err != nil {
		a.logger.Slog().Error("server exited with error", "error", err)
		return err
	}
	return nil
}

func main() {
	if err := run(); err != nil {
		log.Printf("%v", err)
		os.Exit(1)
	}
}
