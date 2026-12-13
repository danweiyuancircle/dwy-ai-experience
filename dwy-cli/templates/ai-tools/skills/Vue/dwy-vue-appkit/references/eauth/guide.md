先按 [版本与源码定位](../version-resolution.md) 确认项目实际依赖，再读取本资料中的版本说明。

# @dwydev/eauth

0.3.0 起前端使用 `@dwydev/eauth`。从 `@dwydev/auth-web` 迁移时同步更新依赖和导入，保留 EAdminLogin 与 EAdminLoginProps。后端认证包不变。

管理员 Cookie 登录表单与会话；宿主提供 EConfigProvider、样式和成功导航。

先核实 npm 精确版本可安装，再对照锁文件、实际声明和对应标签下的 `frontend/eauth`。Git 标签和 Playground 工作区预览不能证明 npm 已发布。使用 Bearer 令牌、独立续期或第三方登录的项目先核对后端会话契约，禁止把普通用户登录直接替换成管理员 Cookie 会话。
