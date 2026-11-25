<div align="center">

<img src="assets/icons/cake.svg" width="72" alt="岁笺">

# 岁笺

**记住每一个重要的日子**

[![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Tests](https://img.shields.io/badge/Tests-328%20passed-brightgreen)](test/)
[![License](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

</div>

完全离线的 Android 应用。不需要账号，只有搜角色时才联网。

---

## 功能

**生日簿** — 829 个内置动漫角色（离线可搜）+ 身边人。三段分组：当日 / 最近 7 天 / 全部。可设多条提醒（提前 0–30 天 × 任意时刻），改完即生效。

**日记** — 富文本，隐藏 Markdown 语法。底部五个按钮：清单（圆形复选框）、样式、图片（自动转 WebP）、录音（带播放条）、导入文件（点击用系统应用打开）。

**加密日记** — 独立加密库，PBKDF2 60000 轮。离开自动上锁，支持指纹。

**备忘录** — 待办、置顶、提醒时间。

**日历** — 月视图，每格显示农历，整页可滚动。选中看星座、干支、节气、宜忌。

**备份** — `.sjb` 加密包（AES-256-GCM），含头像、图片、录音、附件。

**外观** — 深浅色全适配，Android 12+ 动态取色， SVG 图标。

---

## 快速开始

```bash
git clone https://github.com/zhaogb612/SC_SuiFa.git && cd SC_SuiFa
flutter pub get
dart run build_runner build --force-jit
flutter build apk --release --split-per-abi
```

装 `app-arm64-v8a-release.apk`（28.5 MB）。

> 不用 `--split-per-abi` 会把三种架构全打进去，约 100 MB。

```bash
flutter analyze                  # 检查
flutter test --no-test-assets    # 328 个测试
```

改表结构后**必须**重跑 build_runner。环境搭建见 [scripts/README.环境.md](scripts/README.环境.md)。

---

## 技术栈

Flutter 3.50 · Riverpod · go_router · drift + sqlite3 · flutter_quill · lunar

**取舍：**

- **农历用本地库** — 确定性计算，接 API 只会「没网就看不到」
- **图片用纯 Dart 编码** — 原生库要 52MB 的 Kotlin 编译器，本机反复下载卡死。慢 1–2 秒但能构建
- **日历自己画** — 只需一种展示，引依赖要迁就它的主题


---

## 数据来源

[Bangumi](https://bgm.tv) · [AniList](https://anilist.co) · [lunar](https://pub.dev/packages/lunar)

角色版权归原作者与版权方，本项目仅作个人记录之用。

## 许可证

[MIT](LICENSE) © 2026 岁笺 contributors
