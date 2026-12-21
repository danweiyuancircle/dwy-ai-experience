# Go 后台四层结构与依赖方向

适用于 Go 后台应用项目（单仓多模块或标准 `cmd/` + `internal/` 布局）。路由、GORM 与安全编码见 `dwy-gin`，自有基础库使用见 `dwy-go-appkit`。

## 一、四层职责（冻结）

| 层 | 典型目录 | 判定标准 | 禁止 |
| --- | --- | --- | --- |
| **Foundation** | 外部引入 `foundations/backend-go/eapi/*` 或项目 `pkg/` | 换一个完全不同的业务产品仍可原样复用 | 出现本产品业务名词或表结构 |
| **BizFoundation** | `internal/biz/` | 本产品特有，且已被 2 个及以上业务域共用 | 依赖具体 Feature 或装配入口 |
| **Features** | `internal/features/<domain>/` | 按业务域高内聚，可整目录裁剪 | 直接 import 其他 Feature 包 |
| **Assembly** | `cmd/<service>/`、`internal/app/` | 装配配置、资源生命周期、依赖注入与路由挂载 | 编写业务规则与数据计算 |

- **升层克制**：只有第二个业务域或第二个产品真实复用时，才把能力上移到 `internal/biz` 或基础库；禁止以“以后可能复用”为由提前抽象。
- **域内高内聚**：单个业务域内按 `handler.go` / `service.go` / `repo.go` / `model.go` / `dto.go` 组织；小模块可先合并，待单文件明显膨胀（如超过 400 行）再拆分，不预先过度碎裂。

## 二、依赖方向（强制单向无环）

```
cmd/* (Assembly) ──▶ internal/features/* ──▶ internal/biz ──▶ foundations/backend-go/eapi/*
                            ✕ 禁止 Feature 互引
```

| 层 | 允许依赖 | 禁止依赖 |
| --- | --- | --- |
| `cmd/` / `internal/app/` | `internal/features/*`、`internal/biz`、`eapi/*` | 业务计算 |
| `internal/features/orders` | `internal/biz`、所需 `eapi/*` 基础包（如 `eapi/errors`、`eapi/response`） | `cmd/`、`internal/app/`、其他 `internal/features/*` |
| `internal/biz` | `eapi/*` 与标准库/第三方库 | `cmd/`、任何 `internal/features/*` |
| `foundations/backend-go/eapi/*` | 标准库与锁定基础依赖 | 任何业务代码 |

## 三、跨域协作方式

当两个业务域需要协作时，只允许以下三种方式（按 Go 惯例由**消费方定义最小接口**）：

1. **提取公共语义**：若为跨多个业务域的稳定公共模型或策略，上移到 `internal/biz/`。
2. **消费方接口 + 装配层注入**：`orders` 在自身包内定义最小端口接口（如 `type StockDeductor interface { Deduct(ctx context.Context, sku string, qty int) error }`），由 `internal/app` 装配层将 `inventory.Service` 注入 `orders.Service`。
3. **装配层编排**：简单两步流程在 `internal/app` 层组合调用，不让 Feature 之间互相 import。

## 四、目录示例

```
my-go-service/
├── go.mod
├── cmd/
│   └── api/
│       └── main.go              # Assembly：配置、资源初始化、路由挂载、优雅停机
└── internal/
    ├── app/
    │   └── wire.go              # 依赖装配与跨域适配器
    ├── biz/                     # BizFoundation：多业务域共用常量、审计、权限辅助
    └── features/
        ├── auth/
        │   ├── handler.go
        │   ├── service.go
        │   └── model.go
        └── orders/
            ├── handler.go
            ├── service.go
            ├── model.go
            └── handler_test.go
```
