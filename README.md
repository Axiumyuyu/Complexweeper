原项目仓库： [complexweeper](https://github.com/Yueqing-Chen/complexweeper)

# 复扫雷（complexweeper）

经典扫雷的复数 / 双曲复数扩展规则变体。支持 Windows、Linux、Android 三端原生 AOT 构建。

- 圆复数模式（单位 `i`）：8 邻域按 $\pm1$、$\pm i$ 度量计数。
- 双曲模式（单位 `j`，$j^2 = +1$）：8 邻域按 $\pm1$、$\pm j$ 度量计数。
- 首点安全：首点 $3\times3$ 邻域严格 0 雷。
- 五态插旗（`+1`、`-1`、`+i`、`-i`、无旗），Chording 按实/虚部比例校验。
- 双 LED 计雷器、计时器、5 态笑脸、自定义关卡（4~50 边长）、圆复数 / 双曲模式切换、
  彩色 / 黑白高对比主题切换。
- 自动保存进行中对局，重启或重建根 Widget 后恢复盘面、旗帜、计时与模式（恢复后停表，
  首次有效操作继续计时）。
- UI 基于 `package:material_ui/material_ui.dart`，状态管理使用 `ChangeNotifier + ListenableBuilder`；
  `lib/core/` 为纯 Dart，无 Flutter 依赖。

## 目录结构

```
lib/
  core/      纯 Dart 引擎（models、board、度量查表、存档编解码）
  app/       控制器与存储抽象
  ui/        界面（棋盘绘制、LED 条、工具栏、弹窗）
  main.dart  应用入口
assets/      重绘后的图集（atlas_color.png / atlas_mono.png / atlas.json）
素材/        无损 PNG 源文件与原图集说明
test/
  core/      纯 Dart 核心单元测试（35 项）
  widget/    Widget 集成测试（桌面输入、移动输入、自定义关卡、主题、恢复）
```

## 构建与测试

```bash
dart test test/core
flutter test
flutter analyze

# 原生发布构建
flutter build linux --release
flutter build windows --release

# 安卓按 ABI 分开构建
flutter build apk --release --split-per-abi --target-platform android-arm64
flutter build apk --release --split-per-abi --target-platform android-arm
```

CI 见 [.github/workflows/build.yml](.github/workflows/build.yml)：`test` 之后并行构建
Windows x64、Linux x64、Android arm64-v8a、Android armeabi-v7a，产物分别为
`complexweeper-windows-x64.zip`、`complexweeper-linux-x64.tar.gz`、
`complexweeper-arm64-v8a.apk`、`complexweeper-armeabi-v7a.apk`；推送 `v*` 标签时自动发布到 GitHub Release。

## 许可与素材

- 代码与修订后的完整视觉资产按 **GPL-3.0** 发布，见根目录 [LICENSE](LICENSE)。
- 素材来源、槽位清单与修改记录见 [ASSET_NOTICE.md](ASSET_NOTICE.md)。
- 本程序为独立复刻作品，与 Microsoft 公司无隶属关系。
