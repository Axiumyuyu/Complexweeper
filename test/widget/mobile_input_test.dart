/// 移动端交互测试：底部工具栏随模式切换标签、旗工具语义与点按 Chording。
library;

import 'package:complexweeper/app/game_controller.dart';
import 'package:complexweeper/core/models.dart';
import 'package:complexweeper/ui/mobile_toolbar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  group('移动端模式', () {
    testWidgets('圆复数与双曲模式切换后工具栏标签改为 j', (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);

      expect(find.text('+i'), findsOneWidget);
      expect(find.text('-i'), findsOneWidget);
      expect(find.text('+j'), findsNothing);
      expect(find.text('-j'), findsNothing);

      await tester.tap(find.byKey(const Key('menu-mode')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mode-minkowski')));
      await tester.pumpAndSettle();

      expect(c.mode, GameMode.minkowski);
      expect(find.text('+j'), findsOneWidget);
      expect(find.text('-j'), findsOneWidget);
      expect(find.text('+i'), findsNothing);
      expect(find.text('-i'), findsNothing);
      // 工具栏按钮自身仍存在且标签正确。
      expect(
        tester.widget<Text>(find.descendant(
          of: find.byKey(Key(toolKeyName(Tool.imagPos))),
          matching: find.byType(Text),
        )).data,
        '+j',
      );
      expect(
        tester.widget<Text>(find.descendant(
          of: find.byKey(Key(toolKeyName(Tool.imagNeg))),
          matching: find.byType(Text),
        )).data,
        '-j',
      );

      await tester.tap(find.byKey(const Key('menu-mode')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mode-circular')));
      await tester.pumpAndSettle();
      expect(c.mode, GameMode.circular);
      expect(find.text('+i'), findsOneWidget);
      expect(find.text('-i'), findsOneWidget);
      expect(find.text('+j'), findsNothing);
      await teardownGame(tester, c);
    });

    testWidgets('点选旗工具后单指点击：同旗再点取消、异旗覆盖', (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);
      final cell = cellCenter(tester, 4, 4);

      await tester.tap(find.byKey(Key(toolKeyName(Tool.realPos))));
      await tester.pump();
      expect(c.tool, Tool.realPos);

      await tester.tapAt(cell);
      await tester.pump();
      expect(c.board.stateAt(4, 4), CellState.flagRealPos);
      expect(c.status, GameStatus.ready);

      // 同旗再点取消。
      await tester.tapAt(cell);
      await tester.pump();
      expect(c.board.stateAt(4, 4), CellState.closed);

      // 异旗覆盖：先插 +1，再切 -1 覆盖。
      await tester.tapAt(cell);
      await tester.pump();
      expect(c.board.stateAt(4, 4), CellState.flagRealPos);
      await tester.tap(find.byKey(Key(toolKeyName(Tool.realNeg))));
      await tester.pump();
      expect(c.tool, Tool.realNeg);
      await tester.tapAt(cell);
      await tester.pump();
      expect(c.board.stateAt(4, 4), CellState.flagRealNeg);

      // 虚数旗工具同样可设置与取消。
      await tester.tap(find.byKey(Key(toolKeyName(Tool.imagPos))));
      await tester.pump();
      await tester.tapAt(cell);
      await tester.pump();
      expect(c.board.stateAt(4, 4), CellState.flagImagPos);
      await tester.tapAt(cell);
      await tester.pump();
      expect(c.board.stateAt(4, 4), CellState.closed);
      await teardownGame(tester, c);
    });

    testWidgets('点击已翻开数字格触发 Chording', (tester) async {
      final c = makeController(board: chordBoard());
      await pumpGamePage(tester, c);
      expect(c.board.stateAt(3, 3), CellState.closed);

      await tester.tapAt(cellCenter(tester, 2, 2));
      await tester.pump();

      expect(c.board.stateAt(1, 2), CellState.opened);
      expect(c.board.stateAt(2, 1), CellState.opened);
      expect(c.board.stateAt(2, 3), CellState.opened);
      expect(c.board.stateAt(3, 1), CellState.opened);
      expect(c.board.stateAt(3, 2), CellState.opened);
      expect(c.board.stateAt(3, 3), CellState.opened);
      // 邻域旗帜保持原样。
      expect(c.board.stateAt(1, 1), CellState.flagRealPos);
      expect(c.board.stateAt(1, 3), CellState.flagRealPos);
      expect(c.status, GameStatus.playing);
      await teardownGame(tester, c);
    });

    testWidgets('翻格工具下点击未翻开格会翻开并布雷', (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);
      expect(c.tool, Tool.open);
      expect(c.status, GameStatus.ready);

      await tester.tapAt(cellCenter(tester, 2, 2));
      await tester.pump();

      expect(c.status, GameStatus.playing);
      expect(c.board.minesGenerated, isTrue);
      expect(c.board.stateAt(2, 2), CellState.opened);
      await teardownGame(tester, c);
    });

    testWidgets('移动端不响应鼠标按键；鼠标事件仍由桌面路径处理', (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);
      // 无触摸工具选择时鼠标左键走桌面路径也能翻开，证明两条输入路径互不干扰。
      await mouseClick(tester, cellCenter(tester, 3, 3), 1);
      expect(c.board.stateAt(3, 3), CellState.opened);
      await teardownGame(tester, c);
    });
  });
}
