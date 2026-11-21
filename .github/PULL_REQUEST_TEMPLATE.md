## 这个 PR 做了什么

<!-- 一句话说明 -->

## 关联 Issue

<!-- 如 Closes #123 -->

Closes #

## 变更类型

- [ ] 新功能（feat）
- [ ] 缺陷修复（fix）
- [ ] 文档（docs）
- [ ] 重构（refactor）
- [ ] 性能优化（perf）
- [ ] 测试（test）
- [ ] 构建 / CI（chore）

## 影响范围

- [ ] `core/`
- [ ] `domain/`
- [ ] `data/`
- [ ] `features/home`
- [ ] `features/diary`
- [ ] `features/settings`
- [ ] `shared/`
- [ ] 文档
- [ ] CI / 脚本

## 检查清单

### 必须

- [ ] `dart format .` 已执行
- [ ] `flutter analyze` 零告警
- [ ] `flutter test` 全部通过
- [ ] 已阅读并按 [CONTRIBUTING.md](../CONTRIBUTING.md) 的分层约束组织代码

### 若涉及 UI

- [ ] 未使用 `Icon(Icons.*)`（已用 `AppIcon`）
- [ ] 未出现 emoji
- [ ] 未硬编码颜色（已用 `AppColors`）
- [ ] 未硬编码间距（已用 `AppSpacing`）
- [ ] 已附截图（**必须**）
- [ ] 字号放大到 200% 不破版

### 若涉及领域逻辑

- [ ] 已补充单元测试
- [ ] 已覆盖边界条件（闰年 / 跨年 / 当天 / 明天）

### 若涉及数据模型

- [ ] 已更新 `docs/09-数据模型.md`
- [ ] 已递增 `schemaVersion` 并编写迁移
- [ ] 已测试从旧版本迁移

### 若涉及新依赖

- [ ] 已在 `README.md` 的技术栈表中说明
- [ ] 已说明引入理由
- [ ] 已确认许可证兼容 MIT

## 截图

<!-- UI 变更必须提供 -->

## 备注

<!-- 需要 reviewer 特别注意的地方 -->
