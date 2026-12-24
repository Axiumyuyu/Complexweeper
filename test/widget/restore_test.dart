/// 自动恢复测试：模拟保存进度后重建根 Widget，验证棋盘、模式与双 LED 完全恢复。
library;

import 'package:complexweeper/app/game_controller.dart';
import 'package:complexweeper/app/storage.dart';
import 'package:complexweeper/core/board.dart';
import 'package:complexweeper/core/models.dart';
import 'package:complexweeper/main.dart';
import 'package:complexweeper/ui/atlas_loader.dart';
import 'package:complexweeper/ui/led_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// 5×5 双曲受控盘面：两枚实雷（一正一负）、一枚虚雷，中心附近已翻开一格。
Board _minkowskiBoard() {
  const width = 5;
  const height = 5;
  final mines = List<MineType?>.filled(width * height, null);
  mines[0 * width + 0] = MineType.realPos;
  mines[0 * width + 1] = MineType.realNeg;
  mines[0 * width + 2] = MineType.imagPos;
  final states = List<CellState>.filled(width * height, CellState.closed);
  states[4 * width + 4] = CellState.opened;
  return Board.fromMines(
    mode: GameMode.minkowski,
    width: width,
    height: height,
    mines: mines,
    states: states,
    status: GameStatus.playing,
  );
}

Future<GameController> pumpApp(WidgetTester tester, GameController c) async {
  await c.initialized;
  await tester.pumpWidget(
    ComplexweeperApp(controllerOverride: c, atlasOverride: AtlasBundle.empty()),
  );
  await tester.pump();
  return c;
}

void main() {
  group('自动恢复', () {
    testWidgets('重建根 Widget 后棋盘状态、模式、计时与双 LED 计雷器完全恢复',
        (tester) async {
      final storage = MemoryStorage();
      final c1 = makeController(board: _minkowskiBoard(), storage: storage);
      await pumpApp(tester, c1);
      expect(c1.mode, GameMode.minkowski);
      expect(c1.status, GameStatus.playing);
      expect(c1.hasUnsavedProgress, isTrue);

      // 让盘面与计雷器都产生可区分的变化：实旗两种、虚旗一种，再推进 5 秒。
      c1.cycleFlagAt(4, 3);
      expect(c1.board.stateAt(4, 3), CellState.flagRealPos);
      c1.cycleFlagAt(4, 3);
      expect(c1.board.stateAt(4, 3), CellState.flagRealNeg);
      c1.cycleFlagAt(4, 2);
      c1.cycleFlagAt(4, 2);
      c1.cycleFlagAt(4, 2);
      expect(c1.board.stateAt(4, 2), CellState.flagImagPos);
      c1.tick(seconds: 3);
      c1.tick(seconds: 2);
      await tester.pump();
      expect(c1.elapsedSeconds, 5);
      expect(c1.realLedText, '1');
      expect(c1.imagLedText, '0j');
      expect(c1.timerText, '0005');

      // 模拟切后台落盘。
      await c1.flushSave();
      expect(storage.data, isNotNull);
      final savedStates = List<CellState>.of(c1.board.states);
      final savedMines = List<MineType?>.of(c1.board.mines);

      // 卸载并释放旧的根 Widget / 控制器。
      await tester.pumpWidget(const SizedBox());
      c1.dispose();
      await tester.pump();

      // 用同一份存档重建根 Widget。
      final c2 = makeController(storage: storage);
      await pumpApp(tester, c2);

      expect(c2.mode, GameMode.minkowski);
      expect(c2.config, const GameConfig(width: 5, height: 5, totalMines: 3));
      expect(c2.status, GameStatus.playing);
      expect(c2.board.minesGenerated, isTrue);
      expect(c2.board.states, savedStates);
      expect(c2.board.mines, savedMines);
      expect(c2.board.stateAt(4, 3), CellState.flagRealNeg);
      expect(c2.board.stateAt(4, 2), CellState.flagImagPos);
      expect(c2.board.stateAt(4, 4), CellState.opened);
      expect(c2.elapsedSeconds, 5);
      expect(c2.timerText, '0005');
      // 恢复后停表，等待下一次有效操作。
      expect(c2.timerPaused, isTrue);
      expect(c2.realLedText, c1.realLedText);
      expect(c2.imagLedText, c1.imagLedText);
      expect(c2.realLedText, '1');
      expect(c2.imagLedText, '0j');

      // 界面上的双 LED、计时器与棋盘都按恢复后的数据渲染。
      expect(find.byKey(const Key('board')), findsOneWidget);
      expect(
        tester.widget<LedDisplay>(find.byKey(const Key('led-real'))).text,
        '1',
      );
      expect(
        tester.widget<LedDisplay>(find.byKey(const Key('led-imag'))).text,
        '0j',
      );
      expect(
        tester.widget<LedDisplay>(find.byKey(const Key('led-time'))).text,
        '0005',
      );
      expect(find.text('1'), findsWidgets);
      expect(find.text('0j'), findsOneWidget);
      expect(find.text('0005'), findsOneWidget);
      expect(find.text('双曲'), findsOneWidget);
      expect(tester.getSize(find.byKey(const Key('board'))), const Size(80, 80));
      expect(tester.takeException(), isNull);

      // 恢复后第一次有效操作会重启计时。
      c2.cycleFlagAt(4, 1);
      await tester.pump();
      expect(c2.timerPaused, isFalse);
      expect(c2.board.stateAt(4, 1), CellState.flagRealPos);

      await teardownGame(tester, c2);
    });

    testWidgets('仅插旗的未布雷对局恢复后仍为 ready，LED 显示占位符', (tester) async {
      final storage = MemoryStorage();
      final c1 = makeController(storage: storage);
      await pumpApp(tester, c1);
      expect(c1.status, GameStatus.ready);
      expect(c1.realLedText, '--');
      expect(c1.imagLedText, '--i');
      c1.cycleFlagAt(1, 1);
      c1.cycleFlagAt(1, 2);
      await tester.pump();
      expect(c1.hasUnsavedProgress, isTrue);
      final savedStates = List<CellState>.of(c1.board.states);

      await c1.flushSave();
      expect(storage.data, isNotNull);
      await tester.pumpWidget(const SizedBox());
      c1.dispose();
      await tester.pump();

      final c2 = makeController(storage: storage);
      await pumpApp(tester, c2);

      expect(c2.status, GameStatus.ready);
      expect(c2.board.minesGenerated, isFalse);
      expect(c2.board.states, savedStates);
      expect(c2.board.stateAt(1, 1), CellState.flagRealPos);
      expect(c2.board.stateAt(1, 2), CellState.flagRealPos);
      expect(c2.elapsedSeconds, 0);
      expect(c2.realLedText, '--');
      expect(c2.imagLedText, '--i');
      expect(
        tester.widget<LedDisplay>(find.byKey(const Key('led-real'))).text,
        '--',
      );
      expect(
        tester.widget<LedDisplay>(find.byKey(const Key('led-imag'))).text,
        '--i',
      );

      // 恢复后的首次点击在未布雷盘面上正常开始对局并布雷。
      c2.openCell(4, 4);
      await tester.pump();
      expect(c2.status, GameStatus.playing);
      expect(c2.board.minesGenerated, isTrue);
      await teardownGame(tester, c2);
    });

    testWidgets('存档损坏时静默回退到默认新局', (tester) async {
      final storage = MemoryStorage()..data = '{"schemaVersion":1,"mode":"oops"}';
      final c = makeController(storage: storage);
      await pumpApp(tester, c);

      expect(c.status, GameStatus.ready);
      expect(c.config, const GameConfig(width: 9, height: 9, totalMines: 10));
      expect(c.mode, GameMode.circular);
      expect(c.realLedText, '--');
      expect(c.imagLedText, '--i');
      expect(storage.data, isNull);
      expect(find.byKey(const Key('board')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await teardownGame(tester, c);
    });

    testWidgets('对局结束后清空存档，重建后不会恢复旧局', (tester) async {
      final storage = MemoryStorage();
      final c1 = makeController(storage: storage);
      await pumpApp(tester, c1);
      // 先保存一次进行中的进度。
      c1.openCell(4, 4);
      c1.cycleFlagAt(0, 0);
      await tester.pump();
      await c1.flushSave();
      expect(storage.data, isNotNull);

      // 直接触发落败：把存档置为已结束状态不合法，这里用正常路径——把雷翻出来。
      // 9×9 棋盘只有一个安全首点区域，直接用控制器逐个翻开直到踩雷。
      final board = c1.board;
      var exploded = false;
      for (var i = 0; i < board.length && !exploded; i++) {
        final state = board.states[i];
        if (state == CellState.closed) {
          c1.openCell(board.rowOf(i), board.colOf(i));
          exploded = board.status == GameStatus.lost;
        }
      }
      await tester.pump();
      expect(exploded, isTrue);
      expect(c1.status, GameStatus.lost);
      await c1.flushSave();
      await tester.pump();
      expect(storage.data, isNull);

      await tester.pumpWidget(const SizedBox());
      c1.dispose();
      await tester.pump();

      final c2 = makeController(storage: storage);
      await pumpApp(tester, c2);
      expect(c2.status, GameStatus.ready);
      expect(c2.config, const GameConfig(width: 9, height: 9, totalMines: 10));
      expect(c2.board.minesGenerated, isFalse);
      expect(c2.board.flagRealCount, 0);
      await teardownGame(tester, c2);
    });
  });
}
