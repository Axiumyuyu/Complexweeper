原项目仓库： [complexweeper](https://github.com/Yueqing-Chen/complexweeper)

# 复扫雷（complexweeper）

经典扫雷的复数 / 双曲复数扩展规则变体。支持 Windows、Linux、Android 三端原生 AOT 构建，以及 Web（Flutter Web + Cloudflare Pages）。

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
assets/      重绘后的图集（atlas_color.png / atlas_mono.png / atlas.json）与内嵌中文字体子集
素材/        无损 PNG 源文件与原图集说明
web/         Web 版宿主模板（index.html、manifest.json、图标、_headers、_redirects）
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

# Web 版（静态产物输出到 build/web）
flutter build web --release --no-web-resources-cdn
```

## Web 版

Web 版由同一套 Dart 代码通过 Flutter Web（CanvasKit）构建，存档改用浏览器
`localStorage`（键 `complexweeper.save.json`），Android / 桌面端的文件存档逻辑不受影响。
`--no-web-resources-cdn` 让 CanvasKit 从站点自身的 `canvaskit/` 加载，不依赖 Google CDN；
中文字体使用内嵌的 Noto Sans SC 子集（`assets/fonts/`，OFL-1.1），启动时不联网。

`web/` 是宿主模板目录，构建时会被复制进产物（`index.html` 与 `flutter_bootstrap.js` 由
Flutter 生成）：

- `index.html`：`$FLUTTER_BASE_HREF` 占位、首帧前加载遮罩（`flutter-first-frame` 事件后隐藏）。
- `manifest.json` 与 `icons/`、`favicon.png`：PWA 清单与图标。
- `_headers`、`_redirects`：Cloudflare Pages 的缓存头（入口不缓存、资源短缓存）与 SPA 回退。

### 部署到 Cloudflare Pages

1. 在本地构建：

   ```bash
   flutter build web --release --no-web-resources-cdn
   ```

2. 在 Cloudflare 控制台的 **Workers & Pages → Create → Pages → Upload assets** 中，
   把 `build/web` 整个目录（或打包后的 zip）拖进去即可发布，无需本地安装额外工具。
   之后每次更新重复这一步即可。构建产物里的 `_headers`、`_redirects` 会被 Pages 自动识别。

### 单独仓库 + Git 集成

由于 Cloudflare Pages 的构建镜像默认不带 Flutter，单独建一个“只装 Web 产物”的仓库最省事：

1. 本地执行 `flutter build web --release --no-web-resources-cdn`。
2. 把 `build/web/` **里面的内容**（不是整个目录）复制到单独仓库根目录，提交并推送。
3. Cloudflare Pages 连接该仓库：Framework preset 选 **None**，Build command 留空
   （或填 `exit 0`），Build output directory 填 `/`。

这样 Pages 每次从仓库拉到的就是已构建好的静态文件，`_headers`、`_redirects` 同样生效，
服务器端不需要装 Flutter。

CI 的 `build-web` job 会构建并上传 `complexweeper-web.zip` 产物，可作为部署包来源。

CI 见 [.github/workflows/build.yml](.github/workflows/build.yml)：`test` 之后并行构建
Windows x64、Linux x64、Android arm64-v8a、Android armeabi-v7a 与 Web，产物分别为
`complexweeper-windows-x64.zip`、`complexweeper-linux-x64.tar.gz`、
`complexweeper-arm64-v8a.apk`、`complexweeper-armeabi-v7a.apk`、`complexweeper-web.zip`；
推送 `v*` 标签时自动发布到 GitHub Release。

## 许可与素材

- 代码与修订后的完整视觉资产按 **GPL-3.0** 发布，见根目录 [LICENSE](LICENSE)。
- 素材来源、槽位清单与修改记录见 [ASSET_NOTICE.md](ASSET_NOTICE.md)。
- 本程序为独立复刻作品，与 Microsoft 公司无隶属关系。
