# 图标资源

本目录存放应用使用的全部 **SVG 图标**（24 个）。

## 生成方式

图标由 `scripts/gen-icons.ps1` 统一生成，**不要手工编辑单个文件**。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/gen-icons.ps1
```

用脚本生成而非逐个下载的理由：

- 保证 24 个图标的描边宽度、圆角、视口完全一致
- 调整风格时只改脚本一处
- 不依赖外部下载，可离线复现

## 统一规格

| 属性 | 值 |
|---|---|
| 视口 | `24 × 24` |
| 描边宽度 | `1.5` |
| 端点 | `round` |
| 连接 | `round` |
| 填充 | `none` |
| 颜色 | `currentColor`（由 AppIcon 着色） |
| 编码 | UTF-8 **无 BOM** |

## 为什么用 currentColor

图标本身不带颜色，由 `AppIcon` 组件通过 `ColorFilter` 注入主题色。
这样同一个 SVG 可用于主色、次色、禁用态，无需准备多份。

## 图标清单

| 文件 | 用途 |
|---|---|
| `cake.svg` | 生日 |
| `calendar.svg` | 日历 |
| `clock.svg` | 精确提醒 |
| `bell.svg` / `bell-off.svg` | 通知开 / 关 |
| `battery.svg` | 后台可靠提醒 |
| `shield.svg` | 权限 |
| `lock.svg` / `unlock.svg` | 加密 / 解锁 |
| `fingerprint.svg` | 生物识别 |
| `notebook.svg` | 日记 |
| `user.svg` | 人物 |
| `heart.svg` | 收藏 |
| `image.svg` | 头像 |
| `search.svg` | 搜索 |
| `plus.svg` | 添加 |
| `edit.svg` | 编辑 |
| `trash.svg` | 删除 |
| `download.svg` / `upload.svg` | 导出 / 导入 |
| `share.svg` | 分享 |
| `settings.svg` | 设置 |
| `chevron-right.svg` | 右箭头 |
| `arrow-left.svg` | 返回 |

## CI 校验

`scripts/check-no-material-icons.ps1` 会检查源码中是否出现
`Icon(Icons.*)`、emoji 与硬编码颜色，确保「全 SVG 图标」约定不被破坏。
