# 角色数据集

本目录存放**内置的角色生日数据集**，随应用打包，用于离线搜索。

## 文件

| 文件 | 说明 |
|---|---|
| `characters.json` | 角色数据集（**当前为占位数据**，需运行抓取脚本替换） |

## 当前状态

> ⚠️ **当前 `characters.json` 是手工编写的占位数据，仅含 3 条示例记录。**
>
> 它的作用是让应用在数据集生成之前**也能正常启动并跑通搜索流程**
> ——避免因资源缺失导致 `rootBundle.loadString` 抛异常。
>
> 正式数据需要先完成 P0（API 验证）与 P2（抓取脚本实现），
> 在具备正常网络环境的机器上运行：
>
> ```bash
> dart run scripts/fetch_characters.dart
> ```
>
> 生成后覆盖本目录下的 `characters.json`。
> 可通过 `meta.version` 字段区分：占位数据的版本号以 `-placeholder` 结尾。

## 格式

> **⚠️ 2026-11-22 修订**：P0 实测发现 AniList 不支持中文检索
> （见 `scripts/api-samples/P0-验证报告.md`），因此数据集**必须自带拼音字段**。
> 中文检索能力完全由数据集提供，不再依赖上游 API。

```json
{
  "meta": {
    "version": "2026.11",
    "generatedAt": "2026-11-22T00:00:00Z",
    "count": 32000,
    "sources": ["anilist", "bgm"]
  },
  "characters": [
    {
      "id": "anilist:12345",
      "name": "雷姆",
      "nameNative": "レム",
      "nameOriginal": "Rem",
      "aliases": ["蕾姆", "Rem"],
      "pinyin": "leimu",
      "pinyinInitials": "lm",
      "month": 2,
      "day": 2,
      "avatar": "https://s4.anilist.co/file/anilistcdn/character/large/....jpg",
      "source": "anilist",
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
| `characters[].nameNative` | string | ❌ | **日文原名**，如 `レム` |
| `characters[].nameOriginal` | string | ❌ | **罗马音**，如 `Rem`。AniList 搜索唯一能命中的形式 |
| `characters[].aliases` | string[] | ❌ | 别名 |
| `characters[].pinyin` | string | ❌ | **拼音全拼**（小写无空格），如 `leimu` |
| `characters[].pinyinInitials` | string | ❌ | **拼音首字母**（小写），如 `lm` |

### 为什么需要三个名称字段

P0 实测（`scripts/api-samples/P0-验证报告.md`）证明：

| 输入 | AniList 搜索能否命中 |
|---|---|
| `Rem`（罗马音） | ✅ 命中 |
| `レム`（日文） | ❌ 返回五条悟等无关角色 |
| `雷姆`（中文） | ❌ 同上 |

而 Bangumi 在网络受限时不可达。因此：

- `name` 用于**界面显示**（中文用户优先）
- `nameOriginal` 用于**与 AniList 对齐和搜索**
- `nameNative` 用于**日文用户检索**
- `pinyin` / `pinyinInitials` 用于**中文输入法检索**

搜索时这五个字段全部参与匹配（见 `CharacterDataset.allNames`）。

### 拼音的生成时机

**在构建数据集时一次性生成**，不在 App 运行时计算：

```dart
// scripts/fetch_characters.dart 中
import 'package:pinyin/pinyin.dart';
final py = PinyinHelper.getPinyinE(name, separator: '');
final initials = PinyinHelper.getShortPinyin(name);
```

这样做的好处：

- 不增加 App 启动开销
- 不引入运行时依赖（`pinyin` 包只在脚本中使用）
- 拼音是静态的，无需重复计算
，用于搜索 |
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
