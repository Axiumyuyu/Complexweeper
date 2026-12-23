/// 主题切换测试：彩色与黑白高对比切换无报错、状态不丢失。
library;

import 'dart:math';

import 'package:complexweeper/app/game_controller.dart';
import 'package:complexweeper/core/board.dart';
import 'package:complexweeper/core/models.dart';
import 'package:complexweeper/main.dart';
import 'package:complexweeper/ui/atlas_loader.dart';
import 'package:complexweeper/ui/led_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Future<GameController> pumpApp(WidgetTester tester, GameController c) async {
  await c.initialized;
  await tester.pumpWidget(
    ComplexweeperApp(controllerOverride: c, atlasOverride: AtlasBundle.empty()),
  );
  await tester.pump();
  return c;
}

void main() {
  group('主题切换', () {
    testWidgets('彩色 ↔ 黑白高对比来回切换无异常，棋盘与模式状态保持', (tester) async {
      final c = makeController(
        board: Board.newBoard(
          const GameConfig(width: 9, height: 9, totalMines: 10),
          GameMode.minkowski,
          random: Random(1),
        ),
      );
      await pumpApp(tester, c);

      // 先制造一些可观察的进度：翻开一格、插一面旗。
      await tester.tapAt(cellCenter(tester, 4, 4));
      await tester.pump();
      c.cycleFlagAt(0, 0);
      await tester.pump();
      final beforeStates = List<CellState>.of(c.board.states);
      final beforeRevision = c.board.revision;
      final beforeRevealed = c.board.openedCount;
      final beforeElapsed = c.elapsedSeconds;
      expect(c.theme, AppTheme.color);
      expect(find.byKey(const Key('board')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('menu-theme')));
      await tester.pump();

      expect(c.theme, AppTheme.mono);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('board')), findsOneWidget);
      expect(find.byKey(const Key('led-real')), findsOneWidget);
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.theme!.brightness, Brightness.dark);
      expect(app.theme!.colorScheme.brightness, Brightness.dark);
      expect(c.mode, GameMode.minkowski);
      expect(c.board.states, beforeStates);
      expect(c.board.revision, beforeRevision);
      expect(c.board.openedCount, beforeRevealed);
      expect(c.elapsedSeconds, beforeElapsed);
      expect(c.status, GameStatus.playing);
      expect(c.realLedText, isNot('--'));
      expect(c.imagLedText, endsWith('j'));
      expect(
        tester.widget<LedDisplay>(find.byKey(const Key('led-real'))).text,
        c.realLedText,
      );
      expect(
        tester.widget<LedDisplay>(find.byKey(const Key('led-imag'))).text,
        c.imagLedText,
      );

      // 切回彩色。
      await tester.tap(find.byKey(const Key('menu-theme')));
      await tester.pump();
      expect(c.theme, AppTheme.color);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('board')), findsOneWidget);
      final appBack = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(appBack.theme!.colorScheme.brightness, Brightness.light);
      expect(c.board.states, beforeStates);
      expect(c.board.revision, beforeRevision);
      expect(c.board.openedCount, beforeRevealed);
      expect(c.elapsedSeconds, beforeElapsed);
      expect(c.mode, GameMode.minkowski);
      expect(c.status, GameStatus.playing);

      await teardownGame(tester, c);
    });

    testWidgets('切换主题后仍可继续插旗与翻开，且黑白主题下渲染整盘无异常',
        (tester) async {
      final c = makeController();
      await pumpApp(tester, c);
      await tester.tap(find.byKey(const Key('menu-theme')));
      await tester.pump();
      expect(c.theme, AppTheme.mono);
      expect(tester.takeException(), isNull);

      c.cycleFlagAt(0, 0);
      c.cycleFlagAt(0, 1);
      await tester.pump();
      expect(c.board.stateAt(0, 0), CellState.flagRealPos);
      expect(c.board.stateAt(0, 1), CellState.flagRealPos);
      final before = List<CellState>.of(c.board.states);

      await tester.tap(find.byKey(const Key('menu-theme')));
      await tester.pump();
      expect(c.theme, AppTheme.color);
      expect(c.board.states, before);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('menu-theme')));
      await tester.pump();
      expect(c.theme, AppTheme.mono);
      expect(c.board.states, before);
      expect(tester.takeException(), isNull);
      await teardownGame(tester, c);
    });
  });
}
