# Bangumi 反代 API 探查报告

> 探查时间：2026-11-22
> 目的：解决「数据集无中文名」这一最大技术债

---

## 一、结论

**找到可用方案，且质量远超预期。**

| 服务 | 地址 | 状态 | 用途 |
|---|---|---|---|
| **Bangumi API 反代** | `https://bgmapi.anibt.net` | ✅ **完全可用** | 角色数据、中文名 |
| Bangumi 图片反代 | `https://bgmimg.anibt.net` | ✅ 可用 | 头像图片 |
| bangumi.wiki | `https://bangumi.wiki` | ⚠️ 被 Anubis 反爬拦截 | 网页镜像，非 API |

### 为什么这个反代重要

当前数据集（669 条，来自 AniList）**只有罗马音与日文名，没有中文名**。
导致：
- 搜索「雷姆」搜不到，必须输 `Rem`
- 列表显示 `Rei Ayanami` 而非「绫波丽」

接入 Bangumi 反代后，可以拿到：
- **简体中文名**（如「鲁路修·兰佩路基」「蕾姆」）
- 精确的 `birth_mon` / `birth_day` 整数
- 角色-作品关联

---

## 二、接口实测

### 2.1 角色详情

```
GET https://bgmapi.anibt.net/v0/characters/{id}
```

**实测样本（id=1）**：

```json
{
  "id": 1,
  "name": "ルルーシュ・ランペルージ",
  "birth_mon": 12,
  "birth_day": 5,
  "birth_year": null,
  "images": {
    "large": "https://bgmimg.anibt.net/pic/crt/l/7b/3a/1_crt_FEkJM.jpg",
    "medium": "...",
    "small": "..."
  },
  "infobox": [
    { "key": "简体中文名", "value": "鲁路修·兰佩路基" },
    { "key": "别名", "value": [...] },
    { "key": "性别", "value": "男" },
    { "key": "生日", "value": "12月5日" },
    { "key": "血型", "value": "A型" }
  ]
}
```

**关键点**：

| 字段 | 说明 |
|---|---|
| `name` | 日文原名 |
| `birth_mon` / `birth_day` | **独立整数**，无需解析字符串 |
| `birth_year` | 多为 null（角色无年份设定） |
| `infobox` 中 `简体中文名` | **中文名在这里**，需遍历查找 |
| `images.large` | 头像，走 `bgmimg.anibt.net` 反代 |

### 2.2 角色搜索

```
POST https://bgmapi.anibt.net/v0/search/characters
Body: { "keyword": "雷姆" }
```

**实测**：搜索「雷姆」返回 10 条，含 `レム`、`Rem`、`レーム` 等。
中文搜索**完全可用**——这是 AniList 做不到的。

> ⚠️ **同名问题**：Bangumi 上有多个「雷姆」。
> id=391 是另一个作品的角色（生日 3/17），
> 而《Re:零》的雷姆是 id=35615（生日 2/2）。
> **必须靠作品关联来精确定位**，不能只凭名字。

### 2.3 作品 → 角色列表

```
GET https://bgmapi.anibt.net/v0/subjects/{subject_id}/characters
```

**实测**：《Re:从零开始的异世界生活》(subject 140001) 返回 **65 个角色**，
带 `relation` 标记（主角 / 配角 / 闲角）。

```json
[
  { "id": 35607, "name": "ナツキ・スバル", "relation": "主角" },
  { "id": 35608, "name": "エミリア", "relation": "主角" },
  { "id": 35615, "name": "レム", "relation": "配角" }
]
```

**这是批量抓取的正确入口**：
从热门作品入手 → 拿角色列表 → 逐个取详情（含中文名）。

### 2.4 作品搜索

```
POST https://bgmapi.anibt.net/v0/search/subjects
Body: { "keyword": "Re:从零开始的异世界生活", "filter": { "type": [2] } }
```

`type: 2` = 动画。返回作品的 `id` 与名称。

### 2.5 角色 → 关联作品

```
GET https://bgmapi.anibt.net/v0/characters/{id}/subjects
```

用于反向确认角色属于哪部作品。

---

## 三、性能数据

| 操作 | 耗时 |
|---|---|
| 角色列表（65 条） | 约 1800ms |
| 单个角色详情 | 约 620ms |

**抓取 1000 个角色的估算**：

- 1000 × 620ms ≈ **10 分钟**（不含限速）
- Bangumi 反代未见明显限流，但仍应节流（建议 500ms/请求）

---

## 四、抓取方案

### 4.1 推荐流程

```
1. 取热门作品列表（按收藏数排序）
   POST /v0/search/subjects  { filter: { type: [2] }, sort: "heat" }
   或遍历已知热门作品 ID

2. 对每部作品取角色列表
   GET /v0/subjects/{id}/characters

3. 对每个角色取详情（拿中文名与生日）
   GET /v0/characters/{id}
   节流 500ms

4. 与现有 AniList 数据合并
   按「日文名 + 生日」匹配，中文名从 Bangumi 补齐

5. 输出新的 characters.json
```

### 4.2 数据合并策略

现有 669 条 AniList 数据与新抓的 Bangumi 数据需要对齐：

| 字段 | 来源 |
|---|---|
| `id` | 保留 AniList 的（已有记录不重建） |
| `name`（显示名） | **改为 Bangumi 中文名** |
| `nameNative` | 日文名 |
| `nameOriginal` | 罗马音 |
| `pinyin` / `pinyinInitials` | **由中文名生成**（这是关键补充） |
| `avatar` | 优先 Bangumi（走 bgmimg 反代） |

**匹配依据**：日文名完全相同 或 (罗马音 + 生日) 都匹配。

---

## 五、风险与注意事项

### 5.1 反代稳定性

`bgmapi.anibt.net` 是**个人自建的反代**，不是官方服务。

- 可能随时失效
- 可能有速率限制（未明确公布）
- 不应作为运行时的唯一依赖

> **对策**：只在**构建期**（抓取数据集时）使用，不打包进 App。
> App 运行时仍用内置数据集 + AniList 兜底。

### 5.2 版权与许可

- 反代站声明「只建议自用、内测或受控环境使用，不要公开给他人使用」
- 角色数据版权归各原作方与 Bangumi 所有
- 本项目仅作个人学习用途，数据集随应用分发但不含图片本体（仅 URL）

### 5.3 bangumi.wiki 不可用

该站被 **Anubis 工作量证明**保护（一种反爬机制），
所有 API 路径都返回验证页面而非数据。

**结论**：`bangumi.wiki` 只能用于人工浏览，无法程序化访问。

---

## 六、对项目的意义

| 问题 | 接入前 | 接入后 |
|---|---|---|
| 中文搜索 | ❌ 搜「雷姆」需输 `Rem` | ✅ 直接搜中文 |
| 列表显示 | `Rei Ayanami` | 「绫波丽」 |
| 拼音检索 | ❌ 无中文名无法生成 | ✅ 可自动生成 |
| 数据准确性 | AniList 众包 | Bangumi 中文社群校对 |

**这是当前最高价值的技术改进。**

---

## 七、待办

- [ ] 编写 `scripts/fetch_from_bangumi.dart` 抓取脚本
- [ ] 与现有 AniList 数据合并
- [ ] 由中文名生成拼音字段
- [ ] 头像切换到 bgmimg 反代
- [ ] 更新 `assets/data/README.md` 说明新字段来源
