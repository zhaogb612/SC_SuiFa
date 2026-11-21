# 图标资源

本目录存放应用使用的全部 **SVG 图标**。

## 规则

1. **全部图标必须是 SVG 格式**，不得使用 PNG 或字体图标
2. **禁止使用 emoji** 作为图标替代
3. 图标源推荐 [Phosphor Icons](https://phosphoricons.com)（MIT）或 [Lucide](https://lucide.dev)（ISC）
4. 统一使用**线性（regular）**风格，描边宽度 `1.5`
5. 画布尺寸统一 `256×256`，图形居中，四周留出约 `16px` 内边距
6. 颜色使用 `currentColor` 或纯黑填充，由 `AppIcon` 组件通过 `ColorFilter` 着色

## 命名规范

与 `lib/shared/widgets/app_icon.dart` 中的 `AppIcons` 常量一一对应，使用 kebab-case：

```
assets/icons/<name>.svg
```

## 所需图标清单

| 文件名 | 用途 | Phosphor 对应名 |
|---|---|---|
| `cake.svg` | 生日 | `cake` |
| `calendar.svg` | 日历 | `calendar-blank` |
| `bell.svg` | 通知开启 | `bell` |
| `bell-off.svg` | 通知关闭 | `bell-slash` |
| `clock.svg` | 精确提醒 | `clock` |
| `battery.svg` | 后台可靠提醒 | `battery-charging` |
| `lock.svg` | 加密 | `lock-simple` |
| `unlock.svg` | 解锁 | `lock-simple-open` |
| `fingerprint.svg` | 生物识别 | `fingerprint` |
| `notebook.svg` | 日记 | `notebook` |
| `search.svg` | 搜索 | `magnifying-glass` |
| `plus.svg` | 添加 | `plus` |
| `settings.svg` | 设置 | `gear-six` |
| `chevron-right.svg` | 右箭头 | `caret-right` |
| `arrow-left.svg` | 返回 | `arrow-left` |
| `user.svg` | 人物 | `user` |
| `heart.svg` | 收藏 | `heart` |
| `trash.svg` | 删除 | `trash` |
| `edit.svg` | 编辑 | `pencil-simple` |
| `download.svg` | 导出 | `download-simple` |
| `upload.svg` | 导入 | `upload-simple` |
| `shield.svg` | 权限 | `shield-check` |
| `image.svg` | 头像 | `image` |
| `share.svg` | 分享 | `export` |

## 获取方式

### 方式一：手动下载（推荐）

1. 访问 <https://phosphoricons.com>
2. 搜索对应名称
3. 选择 **Regular** 字重
4. 点击 **SVG** 下载
5. 重命名为上表中的文件名，放入本目录

### 方式二：从 npm 包提取

```bash
npm install @phosphor-icons/core
# SVG 文件位于 node_modules/@phosphor-icons/core/assets/regular/
```

### 方式三：使用脚本批量获取

见 `scripts/fetch-icons.ps1`（待实现）。

## 当前状态

> ⚠️ **本目录当前为空。**
>
> 图标文件需在 P3 阶段补充。在此之前，`AppIcon` 组件会显示一个
> 带边框的占位方块（见 `AppIcon._fallback`），不会导致崩溃。

## 校验

CI 中的 `scripts/check-no-material-icons.ps1` 会检查：

- 源码中是否出现 `Icon(Icons.`
- 源码中是否出现 emoji 字符

图标文件本身的存在性检查在构建时由 `flutter build` 保证。
