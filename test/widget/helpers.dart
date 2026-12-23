/// Widget 测试的共用工具：控制器工厂、挂载主界面、坐标换算与受控盘面。
library;

import 'dart:math';

import 'package:complexweeper/app/game_controller.dart';
import 'package:complexweeper/app/storage.dart';
import 'package:complexweeper/core/board.dart';
import 'package:complexweeper/core/models.dart';
import 'package:complexweeper/ui/atlas_loader.dart';
import 'package:complexweeper/ui/game_page.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// 测试中把自动存档延迟设为一天，避免结束时残留未触发的存档定时器。
const Duration kAutosaveDelay = Duration(days: 1);

/// 棋盘格边长，与 [GamePage] 默认值一致。
const double kCellSize = 16;

/// 构造一个使用内存存档、关闭自动计时、固定随机种子的控制器。
GameController makeController({
  Board? board,
  SaveStorage? storage,
  GameMode mode = GameMode.circular,
}) {
  return GameController(
    storage: storage ?? MemoryStorage(),
    random: Random(1),
    enableTimer: false,
    autosaveDelay: kAutosaveDelay,
    mode: mode,
    board: board,
  );
}

/// 等待控制器读取完存档后，挂载带 [GamePage] 的最小应用。
Future<GameController> pumpGamePage(WidgetTester tester, GameController c) async {
  await c.initialized;
  await tester.pumpWidget(
    MaterialApp(home: GamePage(controller: c, atlas: AtlasBundle.empty())),
  );
  await tester.pump();
  return c;
}

/// 卸载界面并释放控制器，避免残留的监听或定时器泄漏到下一个用例。
Future<void> teardownGame(WidgetTester tester, GameController c) async {
  await tester.pumpWidget(const SizedBox());
  c.dispose();
}

/// 棋盘上 (r, c) 格的全局中心坐标。
Offset cellCenter(WidgetTester tester, int r, int c) {
  final topLeft = tester.getTopLeft(find.byKey(const Key('board')));
  return topLeft +
      Offset(c * kCellSize + kCellSize / 2, r * kCellSize + kCellSize / 2);
}

/// 以给定的鼠标按键掩码点击 [pos]，然后推进一帧。
Future<void> mouseClick(WidgetTester tester, Offset pos, int buttons) async {
  final gesture = await tester.startGesture(
    pos,
    kind: PointerDeviceKind.mouse,
    buttons: buttons,
  );
  await gesture.up();
  await tester.pump();
}

/// 5×5 圆复数受控盘面：中心 (2,2) 已翻开，邻域 (1,1)/(1,3) 为两面正确实旗。
///
/// 满足 Chording 条件（邻域实雷 2、实旗 2），可展开的未翻开邻格为 6 个。
Board chordBoard() {
  const width = 5;
  const height = 5;
  final mines = List<MineType?>.filled(width * height, null);
  mines[1 * width + 1] = MineType.realPos;
  mines[1 * width + 3] = MineType.realPos;
  final states = List<CellState>.filled(width * height, CellState.closed);
  states[2 * width + 2] = CellState.opened;
  states[1 * width + 1] = CellState.flagRealPos;
  states[1 * width + 3] = CellState.flagRealPos;
  return Board.fromMines(
    mode: GameMode.circular,
    width: width,
    height: height,
    mines: mines,
    states: states,
  );
}

/// chordBoard 中心格 (2,2) 的 Chording 预览集合。
const Set<int> kChordPreview = <int>{
  1 * 5 + 2,
  2 * 5 + 1,
  2 * 5 + 3,
  3 * 5 + 1,
  3 * 5 + 2,
  3 * 5 + 3,
};
