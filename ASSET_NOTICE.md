# 素材说明（Asset Notice）

本仓库中的视觉素材分为两类来源。转载、再发布或商用前请阅读本文件。

- 项目代码与修订后的完整视觉资产（`assets/atlas_color.png`、`assets/atlas_mono.png`、
  `assets/atlas.json`）统一按 **GPL-3.0** 发布，完整条款见根目录 `LICENSE`。
- 无损 PNG 源文件位于 `素材/`：`图集.png`、`图集黑白.png`、`图集.json`。
- 以下槽位由本项目重绘，**已不含 Microsoft 原始底框像素**：`closed`、`blank`、
  `flag_1`…`flag_4`、`wrong_1`…`wrong_4`、`right_1`…`right_4`、
  `rightflag_1`…`rightflag_4`、`wrongflag_1`…`wrongflag_4`、`wrongblank`、
  以及所有 `face_*`（`face_normal`、`face_down`、`face_scan`、`face_win`、`face_dead`）
  的底板与凹凸边框。重绘时间：2026-12-23。原 `素材说明.md` 将其中的
  `closed` / `blank` 记为 Microsoft 版权素材；本次重绘后，这两格及其衍生底板均以
  GPL-3.0 发布。

## 一、槽位清单（共 116 个）

### 1. 棋盘格与底板

| 槽位 | 内容 |
| --- | --- |
| `closed` | 未翻开格（已重绘，16×16） |
| `blank` | 已翻开空白格（已重绘，16×16） |
| `flag_1` … `flag_4` | 四种旗帜：`+1`、`-1`、`+i`、`-i`（双曲模式下后两者为 `+j`、`-j`） |
| `hflag_3`、`hflag_4` | 双曲模式 `+j` / `-j` 旗帜 |
| `mine_1` … `mine_4` | 四种雷：`+1`、`-1`、`+i`、`-i`（双曲模式后两者为 `+j`、`-j`） |
| `hmine_3`、`hmine_4` | 双曲模式 `+j` / `-j` 雷 |
| `boom_1` … `boom_4` | 踩中雷 |
| `hboom_3`、`hboom_4` | 双曲模式踩中雷 |
| `wrong_1` … `wrong_4` | 标错旗（红叉） |
| `hwrong_3`、`hwrong_4` | 双曲模式标错旗 |
| `right_1` … `right_4` | 结局正确标记叠加（绿色对勾） |
| `hright_3`、`hright_4` | 双曲模式绿色对勾 |
| `rightflag_1` … `rightflag_4` | 结局正确旗帜叠加（绿色对勾） |
| `hrightflag_3`、`hrightflag_4` | 双曲模式正确旗帜叠加 |
| `wrongflag_1` … `wrongflag_4` | 结局标错旗帜红叉叠加 |
| `hwrongflag_3`、`hwrongflag_4` | 双曲模式标错旗帜红叉叠加 |
| `wrongblank` | 结局漏标真雷的红叉底格 |

### 2. 数字贴图（共 51 个）

圆复数 24 种与双曲模式 39 种的并集，共 51 个：

- `num_*`（24 个）：`0`、`1`、`2`、`4`、`5`、`8`、`9`、`10`、`13`、`16`、`17`、`18`、`20`、
  `25`、`26`、`29`、`32`、`34`、`36`、`37`、`40`、`49`、`50`、`64`；
- `hnum_*`（15 个）：`hnum_3`、`hnum_7`、`hnum_12`、`hnum_15`、`hnum_21`、`hnum_24`、
  `hnum_35`、`hnum_48`，以及带虚部单位的 `hnum_64_i`、`hnum_49_i`、`hnum_48_i`、
  `hnum_36_i`、`hnum_35_i`、`hnum_32_i`、`hnum_25_i`、`hnum_24_i`、`hnum_21_i`、
  `hnum_16_i`、`hnum_15_i`、`hnum_12_i`、`hnum_9_i`、`hnum_8_i`、`hnum_7_i`、
  `hnum_5_i`、`hnum_4_i`、`hnum_3_i`、`hnum_1_i`；
- 其余 `num_*` 为圆复数模式数字。

### 3. LED 与表情

| 槽位 | 内容 |
| --- | --- |
| `led_0` … `led_9` | LED 数字 |
| `led_blank` | LED 空格子 |
| `led_minus` | LED 负号 |
| `led_i` | 圆复数单位 `i` |
| `led_j` | 双曲模式单位 `j` |
| `face_normal`、`face_down`、`face_scan`、`face_win`、`face_dead` | 四向复平面坐标轴风格笑脸，5 态（已重绘底板） |
| `icon` | 程序图标（32×32） |

## 二、署名与修改记录

- 原始自治贴图作者：**青月晓**，按 GPL-3.0 发布。
- 二次修改：本项目重绘 `closed` / `blank` 及依赖相同底板的 `flag_*`、`wrong_*`、
  `right*`、`face_*` 灰底凹凸边框；补齐 `flag_*` 双曲版（`hflag_3`/`hflag_4` 等）、
  `led_j`、`hnum_*` 全套与数字贴图并集；按 `atlas.json` 重新切片。修改时间：2026-12-23。
- 所有修订后的完整视觉资产随本仓库按 **GPL-3.0** 发布，原始 `素材/` 中的 PNG 源文件
  保留用于重现与审计。

## 三、字体

- `assets/fonts/NotoSansSC-Regular.ttf`、`assets/fonts/NotoSansSC-Bold.ttf` 为
  **Noto Sans CJK SC** 的字符子集（仅包含界面实际用到的字符），按 **SIL Open Font License 1.1**
  发布，许可全文见 `assets/fonts/OFL.txt`。Web 端用它代替在线字体回退，其余平台使用系统字体。

## 四、商标

本程序是独立复刻作品，与 Microsoft 公司无隶属关系，也未获得其授权或背书。
"Minesweeper"、"扫雷"及相关商标归各自权利人所有。
