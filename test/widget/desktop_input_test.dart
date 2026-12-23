/// 桌面模式交互测试：左键翻开、右键五态循环、双键 Chording 与拖拽取消。
library;

import 'dart:math';

import 'package:complexweeper/core/board.dart';
import 'package:complexweeper/core/models.dart';
import 'package:complexweeper/ui/board_painter.dart';
import 'package:complexweeper/ui/led_bar.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  group('桌面模式', () {
    testWidgets('左键翻开未翻开格并开始对局', (tester) async {
      final c = makeController(
        board: Board.newBoard(
          const GameConfig(width: 9, height: 9, totalMines: 10),
          GameMode.circular,
          random: Random(1),
        ),
      );
      await pumpGamePage(tester, c);
      expect(c.status, GameStatus.ready);
      expect(c.board.minesGenerated, isFalse);

      await mouseClick(tester, cellCenter(tester, 4, 4), kPrimaryButton);

      expect(c.status, GameStatus.playing);
      expect(c.board.minesGenerated, isTrue);
      expect(c.board.stateAt(4, 4), CellState.opened);
      await teardownGame(tester, c);
    });

    testWidgets('右键每点一次沿 +1 → -1 → +i → -i → 无旗 循环', (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);
      final pos = cellCenter(tester, 4, 4);
      const expected = <CellState>[
        CellState.flagRealPos,
        CellState.flagRealNeg,
        CellState.flagImagPos,
        CellState.flagImagNeg,
        CellState.closed,
      ];
      for (final state in expected) {
        await mouseClick(tester, pos, kSecondaryButton);
        expect(c.board.stateAt(4, 4), state);
        // 插旗不触发首点布雷，也不改变对局状态。
        expect(c.status, GameStatus.ready);
      }

      // 插旗后的格子左键无效，不会翻开。
      await mouseClick(tester, pos, kSecondaryButton);
      expect(c.board.stateAt(4, 4), CellState.flagRealPos);
      await mouseClick(tester, pos, kPrimaryButton);
      expect(c.board.stateAt(4, 4), CellState.flagRealPos);
      expect(c.status, GameStatus.ready);
      await teardownGame(tester, c);
    });

    testWidgets('双键按压显示预览，全部松开才触发 Chording，且不切换相邻旗帜',
        (tester) async {
      final c = makeController(board: chordBoard());
      await pumpGamePage(tester, c);
      final board = c.board;
      expect(board.canChord(2, 2), isTrue);
      final flagsBefore = <int, CellState>{
        for (var i = 0; i < board.length; i++)
          if (board.states[i].hasFlag) i: board.states[i],
      };
      expect(flagsBefore.length, 2);

      final pos = cellCenter(tester, 2, 2);
      final p1 = await tester.startGesture(
        pos,
        pointer: 1,
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryButton,
      );
      await tester.pump();
      expect(tester.widget<FaceButton>(find.byKey(const Key('face-btn'))).face, 'scan');
      expect(tester.widget<BoardView>(find.byKey(const Key('board'))).preview, isEmpty);

      final p2 = await tester.startGesture(
        pos,
        pointer: 2,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryButton,
      );
      await tester.pump();
      expect(tester.widget<FaceButton>(find.byKey(const Key('face-btn'))).face, 'scan');
      expect(
        tester.widget<BoardView>(find.byKey(const Key('board'))).preview,
        kChordPreview,
      );
      expect(board.stateAt(3, 3), CellState.closed, reason: '按住期间不应提前翻开');

      // 先松一个键：Chording 尚未触发，预览仍在。
      await p1.up();
      await tester.pump();
      expect(board.stateAt(3, 3), CellState.closed);
      expect(
        tester.widget<BoardView>(find.byKey(const Key('board'))).preview,
        kChordPreview,
      );

      // 全部松开：触发 Chording。
      await p2.up();
      await tester.pump();
      expect(board.stateAt(1, 2), CellState.opened);
      expect(board.stateAt(2, 1), CellState.opened);
      expect(board.stateAt(2, 3), CellState.opened);
      expect(board.stateAt(3, 3), CellState.opened);
      expect(c.status, GameStatus.playing);
      for (final entry in flagsBefore.entries) {
        expect(board.states[entry.key], entry.value,
            reason: '索引 ${entry.key} 的相邻旗帜不应被额外切换');
      }
      expect(tester.widget<BoardView>(find.byKey(const Key('board'))).preview, isEmpty);
      expect(tester.widget<FaceButton>(find.byKey(const Key('face-btn'))).face, 'normal');
      await teardownGame(tester, c);
    });

    testWidgets('单指针同时按左右键，或按住中键，也能触发 Chording', (tester) async {
      for (final buttons in <int>[
        kPrimaryButton | kSecondaryButton,
        kMiddleMouseButton,
      ]) {
        final c = makeController(board: chordBoard());
        await pumpGamePage(tester, c);
        await mouseClick(tester, cellCenter(tester, 2, 2), buttons);
        expect(c.board.stateAt(3, 3), CellState.opened, reason: 'buttons=$buttons');
        expect(c.board.stateAt(1, 1), CellState.flagRealPos);
        expect(c.board.stateAt(1, 3), CellState.flagRealPos);
        await teardownGame(tester, c);
      }
    });

    testWidgets('按在棋盘上拖动超过阈值后不触发点击', (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);
      final pos = cellCenter(tester, 4, 4);
      final gesture = await tester.startGesture(
        pos,
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryButton,
      );
      await tester.pump();
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(c.board.stateAt(4, 4), CellState.closed);
      expect(c.status, GameStatus.ready);
      await teardownGame(tester, c);
    });
  });
}
