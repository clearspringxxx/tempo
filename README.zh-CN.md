# Tempo

<p align="center">
  <img src="assets/icon_tri.png" width="96" alt="Tempo 图标" />
</p>

<p align="center">
  <b>本地优先的 Android 习惯追踪应用。</b><br />
  养成好习惯、戒掉坏习惯，数据只留在你自己的设备上。
</p>

<p align="center">
  <b>简体中文</b> · <a href="README.md">English</a>
</p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.41%2B-02569B?logo=flutter&logoColor=white" />
  <img alt="Android 9+" src="https://img.shields.io/badge/Android-9.0%2B-3DDC84?logo=android&logoColor=white" />
  <img alt="GPL-3.0-only" src="https://img.shields.io/badge/License-GPL--3.0--only-blue" />
</p>

## 亮点

- **本地优先**：无需账号、没有广告、不做遥测，所有数据都保存在设备本地。
- **一个起点**：设置一个全局开始日期，所有习惯的计划与统计都从那天算起。
- **集中管理**：「习惯」页按分类分组展示全部习惯，新增、编辑、归档都在这里完成。
- **贴合真实生活**：支持每天、指定星期、每周/每月 N 次、每 X 天等频率。
- **提前规划**：给习惯设定具体时间，在计划页浏览任意日期，并可以提前勾选未来的日子。
- **反馈清晰**：连胜、周目标圆环、热力图，以及可回看历史的周/月/年统计。

## 功能

### 习惯

- 三种习惯类型：**养成**好习惯、**戒除**坏习惯，或追踪带目标和单位的**量化**习惯。
- 支持灵活排期、休息日、子步骤清单、封面照片和提醒。
- 「习惯」页把全部习惯按分类分组列出，分组顺序跟随分类排序（长按分类标签即可调整）；新增、编辑、归档习惯都在这里。
- 每周/每月目标以圆形进度显示（例如每周 3 次，完成 1 次即显示 33%）。
- 明天有事时，可以在计划页提前完成未来的安排。

### 开始日期

- 全局设置一个「开始日期」，所有习惯的计划与统计都从这一天算起。
- 把开始日期改到已有记录之后时，会先确认再清除早于该日期的打卡。
- 开始日期之前的日期，计划页只显示一句提示，今天页则显示灰色「未开始」卡片占位。

### 今天与计划

- 「今天」页只聚焦当天应做的习惯：任务、进度、一键打卡；没有安排时会给出提示。
- 「本周已完成」等分组仍按原有设置折叠，不受影响。
- 「计划」页是带周/月条的时间轴：按时间安排习惯、跳转到任意日期，查看当天所有安排。

### 统计

- 周、月、年三种视图，均可左右翻页查看历史。
- 完成次数、活跃天数、完成率、完美天数、连胜、星期与时段分布、习惯排行和趋势图表。

### 数据与隐私

- 本地一键导出与导入备份。
- 自动备份到你选择的文件夹。
- 可选文件夹同步，多设备之间无需服务器。
- 可选生物识别或 PIN 应用锁。
- 简体中文与英文界面、深浅色主题、强调色、紧凑卡片、庆祝特效，以及可切换的启动图标。

## 快速开始

### 环境要求

- Flutter **3.41+**（Dart 3.11+）
- Android SDK，以及运行 Android 9.0（API 28）或更高版本的设备或模拟器

### 运行

```sh
flutter pub get
flutter run -d <android-device>
```

### 检查

```sh
flutter analyze
flutter test
```

### 发布构建

```sh
flutter build apk --release
```

APK 输出到 `build/app/outputs/flutter-apk/app-release.apk`。

发布签名是可选的。创建 `android/key.properties` 并填写你的密钥信息：

```properties
storeFile=/path/to/keystore.jks
storePassword=...
keyAlias=...
keyPassword=...
```

没有该文件时，Release 构建会回退到调试签名。

> **Windows 提示：** Flutter 需要开启「开发者模式」才能创建插件符号链接
> （设置 → 系统 → 开发者选项 → 开发人员模式）。

## 项目结构

```text
lib/
  app/         应用外壳、五标签导航、主题、应用锁
  core/        通用扩展、组件、工具、路由
  features/    习惯（今天/计划/习惯/详情）、统计、设置、引导
  services/    通知、备份、同步、音效、应用图标
  l10n/        ARB 源文件与生成的本地化代码
test/          组件与逻辑测试
android/       Android 宿主工程
```

## 本地化

文案位于 `lib/l10n/app_en.arb` 与 `lib/l10n/app_zh.arb`。
构建时会自动生成代码，也可以手动执行：

```sh
flutter gen-l10n
```

修改文案时请同时更新两个语言文件。

## 来源与许可

Tempo 源自 InlitX 的开源项目 [Streak](https://github.com/InlitX/streak)，
并精简为仅支持 Android、仅保留经典界面的版本（移除了专注计时、笔记/待办、
桌面小组件、游戏化、休假模式以及其他平台）。

基于 **GPL-3.0-only** 许可发布，详见 [LICENSE](LICENSE)。
