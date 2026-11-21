# 角色数据集

本目录存放**内置的角色生日数据集**，随应用打包，用于离线搜索。

## 文件

| 文件 | 说明 |
|---|---|
| `characters.json` | 角色数据集（**当前不存在**，需运行抓取脚本生成） |

## 当前状态

> ⚠️ **数据集尚未生成。**
>
> 需要先完成 P0（API 验证）与 P2（抓取脚本实现），
> 在具备正常网络环境的机器上运行：
>
> ```bash
> dart run scripts/fetch_characters.dart
> ```
>
> 生成后放入本目录。在此之前，应用的搜索功能只能命中用户手动添加的条目。

## 格式

```json
{
  "meta": {
    "version": "2026.11",
    "generatedAt": "2026-11-21T00:00:00Z",
    "count": 32000,
    "sources": ["bgm", "anilist"]
  },
  "characters": [
    {
      "id": "bgm:12345",
      "name": "雷姆",
      "nameOriginal": "レム",
      "aliases": ["Rem", "蕾姆"],
      "month": 2,
      "day": 2,
      "avatar": "https://lain.bgm.tv/pic/crt/l/....jpg",
      "source": "bgm",
      "sourceId": "12345"
    }
  ]
}
```

### 字段说明

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| `meta.version` | string | ✅ | 数据版本，格式 `YYYY.MM`。用于判断是否需要重新导入 |
| `meta.generatedAt` | string | ✅ | 生成时间，ISO 8601 |
| `meta.count` | int | ✅ | 条目总数，用于校验完整性 |
| `meta.sources` | string[] | ✅ | 数据来源 |
| `characters[].id` | string | ✅ | 复合 ID，`<source>:<sourceId>` |
| `characters[].name` | string | ✅ | 显示名，中文优先 |
| `characters[].nameOriginal` | string | ❌ | 原名 |
| `characters[].aliases` | string[] | ❌ | 别名，用于搜索 |
| `characters[].month` | int | ✅ | 月份 1–12 |
| `characters[].day` | int | ✅ | 日 1–31 |
| `characters[].avatar` | string | ❌ | 头像 URL |
| `characters[].source` | string | ✅ | `bgm` / `anilist` / `jikan` |
| `characters[].sourceId` | string | ✅ | 上游 ID |

## 数据过滤规则

生成脚本必须遵守：

1. **剔除无生日的条目**（`month` 或 `day` 为空）
2. **剔除 R18 条目**（AniList 请求时传 `isAdult: false`，并做二次过滤）
3. **去重**：按「原名 + 别名」模糊匹配，冲突时以 Bangumi 为准
4. **校验**：`month ∈ [1,12]`，`day ∈ [1,31]`，且 2/30、4/31 等非法日期需排除

## 体积控制

| 条目数 | 未压缩 | gzip 后 |
|---|---|---|
| 10,000 | ~2 MB | ~600 KB |
| 30,000 | ~6 MB | ~1.8 MB |
| 50,000 | ~10 MB | ~3 MB |

建议控制在 **5 万条以内**，并把 `characters.json` 以 gzip 形式打包
（Flutter 的 asset 打包默认会压缩，无需手动处理）。

## 版权说明

角色数据版权归各原作方及 [Bangumi](https://bgm.tv)、
[AniList](https://anilist.co)、[MyAnimeList](https://myanimelist.net) 所有。

本项目仅存储**名称、生日、头像链接**等基础事实性信息，用于个人学习与展示。
头像为远程 URL 引用，不随应用分发。

若相关权利方认为不妥，请联系删除。
