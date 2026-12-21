---
description: 按改动范围检查实现、复用边界和测试位置。
paths:
  - "**/*.{py,ts,tsx,vue,js,jsx,kt,kts,swift,ets,dart}"
---

# 代码质量

## 实现与复用

- 沿用同一功能已有的分层、命名和错误处理。修改共享逻辑前查清调用方，保留不应改变的行为。涉及多个模块时，通过已有公开接口协作。
- 同一业务规则需要一起变化时，在已有维护位置统一修改。只有外观相似、变化原因不同的实现保持独立。缺少实际消费者时不预建抽象、开关或扩展点。
- 新逻辑让权限、请求、展示等职责互相牵制时，在本次改动内按职责拆分。与目标无关的历史问题单独说明，不扩大重构范围。

## 测试位置

行为变更、纯重构和无法自动化的场景按[开发工作流](../SKILL.md)第 2 阶段执行。配置修改影响运行行为时同样适用 TDD。

- 测试放独立目录并镜像源码：`src/foo/bar.ts` → `tests/foo/bar.test.ts`；Python 用 `tests/test_*.py`。禁止把测试和 fixture 写进业务 `src/`。
- Android 用 Gradle 测试源集 `src/test/`、`src/androidTest/`，与 `src/main` 分开，这是合规写法。
- 上面没覆盖的栈：独立测试目录 + 镜像源码 + 该生态主流 runner。栈内目录细则见对应 `dwy-*-testing`。
- 回归范围按项目要求和实际影响确定。改了公共 fixture 或 `conftest.py` 就全量。
- 基础库的 `TEST_CASES.md` 跟测试目录走（`tests/TEST_CASES.md`），和测试文件一起改。
