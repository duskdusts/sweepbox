# SweepBox

[![License: MITNC-1.0](https://img.shields.io/badge/License-MITNC--1.0-red.svg)](https://github.com/the-shop/mitnc/blob/v1.1/versions/MITNC-1.0/LICENSE)

A source-available, offline photo organizer for Android, built with Flutter.

SweepBox 是一个源码可用（source-available）的离线 Android 照片整理工具：打开本机相册后，用「左右滑动浏览、上滑移入回收站、下滑收藏、点击相册分类」的方式整理照片与视频，支持待处理更改、撤销、相册管理、回收站、收藏、智能视图和引导页。

> SweepBox is an independent source-available project. It is not affiliated with, endorsed by, or connected to any third-party commercial photo organizer. Third-party product names and marks belong to their respective owners.

## 功能

| 模块 | 实现 |
| --- | --- |
| 核心整理手势 | 左右滑动切换图片；上滑移入回收站；下滑收藏；点击底部相册分类；长按打开照片操作面板 |
| 组织流程 | 待处理移动/删除统计、Apply / Discard、撤销栈、完成页、空队列、系统确认流程、结束后应用更改 |
| 智能视图 | 所有未分类、最近 30 天、往年今日、截图、重复照片、视频、长视频、按月、文件夹 |
| 重复照片 | 设备端 dHash 感知哈希扫描未分类图片；哈希按批次在后台 isolate 计算并缓存，分组也在独立 isolate 中完成，相似照片相邻排列，可逐张保留/收藏/删除 |
| 相册 | 新建相册（可仅存在于 SweepBox 或同时写入系统相册）、导入已有相册、重命名、移除、置顶、排序、空相册；Albums → Unorganized 中点击系统相册可直接进入该文件夹的滑动整理视图，行尾 IMPORT 保留导入操作 |
| 相册与系统相册 | 通过 Android MediaStore 移动原文件；新建相册写入 `Pictures/SweepBox/`；移动按目标相册分组触发系统写入授权，删除由系统确认 |
| 回收站 | 标记待删除、逐张/全部恢复、永久删除（每次都会先弹出确认）、删除结果提示 |
| 照片浏览 | Timeline 按月份分组、Favorites 收藏视图、四列网格、下拉刷新 |
| 全屏查看器 | 左右翻页、缩放、收藏、移动到相册、分享、永久删除；视频使用本地播放器播放 |
| 引导流程 | 欢迎、上滑回收站演示、点击相册演示、媒体权限、整理提醒设置、完成页 |
| 设置 | 品牌卡、Premium 演示入口、存储、版本、使用方法、语言、提醒偏好、文档、重置本地数据 |
| 高级版页面 | 套餐卡片、免费试用开关、恢复购买、模拟订阅成功流程（仅 UI 演示，不会真实扣费） |
| 本地化 | 简体中文 / English，支持跟随系统 |

## 手势与操作

```text
            上滑：移入回收站
                     ↑
左滑：下一张  ←  [照片]  →  右滑：上一张
                     ↓
            下滑：收藏
```

- 点击照片底部相册胶囊：把当前照片分类进该相册。
- 点击标题（如 `UNSORTED`）：打开智能视图选择面板。
- 左上角：撤销最近一次组织操作；右上角：打开回收站并显示待删除数量。
- 长按照片：查看大图、移动到相册、收藏、分享、移入回收站。
- 点击相册胶囊区域的 `New Album...`：新建相册并立即把当前照片放入。
- 有未应用更改时会出现 `PENDING CHANGES` 横条，可随时 `APPLY` 或放弃。
- 收藏会立即写入系统收藏标记；移动与删除在 Apply 后写入系统相册。
- 相册默认为「虚拟相册」（仅保存在 SweepBox 中），也可以选择在 Android Gallery 中创建真实文件夹；对有真实路径的相册执行移动时会调用 MediaStore 写入授权。
- 进入回收站的只是待删除记录；直到 Apply 或「删除全部」并经过系统确认，才会真正删除文件。

## 权限与媒体读取

SweepBox 只读取本机图片和视频，权限申请与读取都在设备上完成：

- Android 13+ 申请 `READ_MEDIA_IMAGES`、`READ_MEDIA_VIDEO`；Android 14+ 同时处理 `READ_MEDIA_VISUAL_USER_SELECTED`（部分访问）；Android 11/12 使用 `READ_EXTERNAL_STORAGE`；移动、删除通过 MediaStore 系统确认接口完成。
- 首屏读取走 `MainActivity` 中的原生 MediaStore 查询：一次取回图片/视频的元数据，再在 Dart 侧构建资产对象。`photo_manager` 用于缩略图、原图/视频文件以及移动/删除/收藏等写入操作；只有原生通道失败时才回退到 `photo_manager` 查询。
- 原生查询有 25 秒超时，回退查询每次 10 秒超时；失败时显示错误和重试入口，不会无限加载。
- 如果系统只授予「仅选中的照片」，应用会明确显示部分访问状态，可通过「管理」调用系统照片选择器继续添加照片，或到系统设置改为允许所有。
- 相册目录由资产的 `relativePath` 在本地分组得到；读取、缩略图和整理都不上传照片，也不依赖网络。

## 环境与运行

- Flutter 3.24.5（Dart 3.5.4）
- Android 11+（API 30+）。移动/删除依赖 MediaStore 的系统授权接口。
- Java 17、Android SDK Platform 34、Build-Tools 34.0.0。

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d <android-device>
```

构建 arm64 APK：

```bash
flutter build apk --release --target-platform android-arm64
```

输出位于 `build/app/outputs/flutter-apk/app-release.apk`。本项目目前**只构建和分发 arm64-v8a 包**：Gradle 的 `abiFilters` 固定为 `arm64-v8a`。CI 位于 `.github/workflows/android-apk.yml`，推送到 `main` 或手动运行 workflow 会执行 analyze/test 并上传 artifact `sweepbox-arm64-apk`。

打 `v*` tag（例如 `v1.0.3`）会触发 `.github/workflows/release.yml`，自动构建 arm64 APK 并创建同名 GitHub Release，附带 `sweepbox-<version>-arm64-v8a.apk` 和 SHA-256 校验文件。该 workflow 不需要配置签名 secret；未配置 release keystore 时会使用 debug 签名，生成的是测试用 APK。

构建产物（`build/`、`dist/` 和 `*.apk`）不会提交到源码仓库。需要安装包时，请使用 CI artifact 或自行构建；正式发布可把 arm64 APK 作为 GitHub Release 附件。

### 签名

`android/app/build.gradle` 会在存在 `android/key.properties` 时使用正式签名，否则回退到 debug 签名，方便本地直接安装。`key.properties` 已被 `.gitignore` 忽略。期望的字段与 Flutter 常规发布签名一致：

```properties
storeFile=/path/to/sweepbox-release.jks
storePassword=...
keyAlias=...
keyPassword=...
```

CI 中如果配置了 `ANDROID_KEYSTORE_BASE64`、`ANDROID_KEYSTORE_PASSWORD`、`ANDROID_KEY_ALIAS`、`ANDROID_KEY_PASSWORD` 四个 secret，workflow 会自动写入临时 keystore 并使用正式签名；未配置时使用 debug 签名构建。debug 签名只适合本地测试，不应作为正式发布包。

## 架构

```text
lib/
  main.dart                    启动、系统 UI、注入依赖
  app.dart                     MaterialApp、locale、AppRoot、权限门禁、Splash
  models.dart                  GalleryAsset / ManagedAlbum / DeviceAlbum / ApplyResult
  state/
    app_controller.dart        全部状态机：队列、任务、相册、待处理更改、撤销、持久化
  services/
    gallery_service.dart       GalleryService 抽象
    native_media_bridge.dart   MainActivity 的 MediaStore 读取通道
    photo_manager_gallery_service.dart
                               原生 MediaStore 查询优先 + photo_manager + photo_manager_image_provider
    duplicate_detector.dart    dHash 计算与相似照片分组
    key_value_store.dart       SharedPreferences 持久化 / 测试用内存实现
    device_storage_service.dart
  pages/
    onboarding/                6 页引导
    organize/                  整理页、滑动卡片、智能视图面板、Apply/Discard、回收站
    photos/                    Timeline / Favorites
    albums/                    相册列表、相册详情、创建/导入/重命名
    more/                      设置、Premium 演示、应用内 FAQ / 隐私 / 条款
    viewer/                    全屏图片/视频查看器
  core/
    l10n.dart                  中文 / English 字符串
    app_theme.dart             颜色、字体、圆角
  utils/links.dart             系统分享
  widgets/                     通用组件与 AppScope
android/app/src/main/kotlin/com/mixproject/sweepbox/MainActivity.kt
                               原生存储信息与 MediaStore 读取通道
```

- 包名：`com.mixproject.sweepbox`
- minSdk 30 / compileSdk 34 / targetSdk 34；Kotlin、Java 17
- 主要依赖：`photo_manager 3.8.0`、`photo_manager_image_provider ^2.2.0`、`video_player ^2.9.5`、`share_plus 10.1.4`、`package_info_plus 8.1.4`、`image ^4.14.0`、`shared_preferences ^2.5.3`（Android 实现固定 2.4.1）、`path_provider ^2.1.5`、`flutter_localizations`

## 测试

```bash
flutter analyze   # 无问题
flutter test      # 37 tests passed
```

测试覆盖：

- 队列过滤、待处理移动/删除、撤销、Discard、Apply 成功与失败路径；
- 智能视图（按月份、文件夹、截图、视频、长视频、往年今日、最近）与顶部标题的缓存统计/切换；
- 相册导入、重命名（含真实文件夹移动）、移除、虚拟相册、本地重置；
- 相册成员、封面与数量缓存随移动/排序正确失效；
- 状态持久化与重启恢复；
- 权限状态：部分访问权限展开后重载、从后台返回时权限升级并刷新、媒体库加载失败后重试；
- 重复照片：只扫描图片、批量哈希与缓存复用、空结果不会重复触发扫描；
- 原生 MediaStore 记录转换为照片/视频资产、相对路径分组与排序；
- dHash 分组；
- Widget 级：完整引导流程、部分访问权限引导停留与继续、相册分类并 Apply、上滑回收站、左滑切换照片、顶部标题切换智能视图、Photos → 全屏查看器 → 收藏、More → Premium 演示、Albums 新建相册、从未整理相册直接进入文件夹整理、中文界面切换、回收站永久删除确认、导入并打开既有相册、部分访问提示与「管理」、媒体库错误与重试。

## 隐私

- 完全离线：不创建账号、不上传照片、不包含统计、广告或追踪 SDK。
- 媒体权限只用于本机显示媒体库、生成缩略图以及整理照片和视频。
- 本地状态（相册、成员关系、收藏标记、偏好、待处理更改）保存在设备上；清除应用数据或卸载应用会删除这些记录。
- 分享操作通过系统分享面板完成；照片不会离开设备，除非你主动分享。

## 已知边界

1. **无云端 / 账号**：项目不包含服务器端、账号登录、云备份或跨设备同步。
2. **高级版是演示**：Premium 页面和套餐交互只演示 UI，不会真实扣费，也不使用应用商店结算；页面内已明确标注。
3. **提醒偏好**：引导页和设置页会保存「整理提醒」偏好，但本项目没有注册通知调度器，提醒开关只影响本地偏好。
4. **SD 卡存储**：设置页的 SD 卡入口目前是占位，使用主存储。
5. **应用图标与品牌**：SweepBox 使用本项目自行绘制的图标，不复用第三方应用图标或宣传素材。
6. **外部链接**：为保持离线与仓库独立性，当前版本不包含商店评价、反馈邮箱或在线文档链接；应用内 FAQ / 隐私 / 条款内容已内置。

## License

本项目使用 **MIT + NO CLAUDE License (MITNC-1.0)**，许可证全文见 [LICENSE](LICENSE)。该许可证属于源码可用（source-available），**不是 OSI 开源许可证**；它将 Anthropic, PBC、其关联方、相关人员及其控制或运营的爬虫、训练管线、Claude 等系统排除在授权之外，其他个人和实体（包括商业使用）仍被允许。许可证文本来自 [the-shop/mitnc](https://github.com/the-shop/mitnc) 的冻结版本 1.0（`versions/MITNC-1.0/LICENSE`）。

Copyright (c) 2026 SweepBox contributors.
