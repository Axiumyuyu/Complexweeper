/// 自定义关卡弹窗测试：拒绝越界与雷数过多，接受合法极值并正确渲染。
library;

import 'package:complexweeper/core/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Future<void> openCustomDialog(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('menu-difficulty')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('preset-custom')));
  await tester.pumpAndSettle();
  expect(find.text('自定义关卡'), findsOneWidget);
}

Future<void> submitText(
  WidgetTester tester, {
  required String width,
  required String height,
  required String mines,
}) async {
  await tester.enterText(find.byKey(const Key('custom-width')), width);
  await tester.enterText(find.byKey(const Key('custom-height')), height);
  await tester.enterText(find.byKey(const Key('custom-mines')), mines);
  await tester.tap(find.byKey(const Key('custom-submit')));
  await tester.pump();
}

void main() {
  group('自定义关卡弹窗', () {
    testWidgets('宽度越界（0 与 51）被拒绝并停留在弹窗', (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);
      await openCustomDialog(tester);

      await submitText(tester, width: '0', height: '9', mines: '10');
      expect(find.text('宽度需在 4 ~ 50 之间'), findsOneWidget);
      expect(find.byKey(const Key('custom-submit')), findsOneWidget);

      await submitText(tester, width: '51', height: '9', mines: '10');
      expect(find.text('宽度需在 4 ~ 50 之间'), findsOneWidget);
      expect(find.byKey(const Key('custom-submit')), findsOneWidget);
      expect(c.config, const GameConfig(width: 9, height: 9, totalMines: 10));
      await teardownGame(tester, c);
    });

    testWidgets('高度越界（3 与 51）被拒绝并停留在弹窗', (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);
      await openCustomDialog(tester);

      await submitText(tester, width: '9', height: '3', mines: '10');
      expect(find.text('高度需在 4 ~ 50 之间'), findsOneWidget);
      expect(find.byKey(const Key('custom-submit')), findsOneWidget);

      await submitText(tester, width: '9', height: '51', mines: '10');
      expect(find.text('高度需在 4 ~ 50 之间'), findsOneWidget);
      expect(find.byKey(const Key('custom-submit')), findsOneWidget);
      await teardownGame(tester, c);
    });

    testWidgets('雷数越界（0、73、4×4 时的 8）被拒绝', (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);
      await openCustomDialog(tester);

      await submitText(tester, width: '9', height: '9', mines: '0');
      expect(find.text('雷数至少为 1'), findsOneWidget);
      expect(find.byKey(const Key('custom-submit')), findsOneWidget);

      await submitText(tester, width: '9', height: '9', mines: '73');
      expect(find.text('雷数不能超过 72'), findsOneWidget);
      expect(find.byKey(const Key('custom-submit')), findsOneWidget);

      await submitText(tester, width: '4', height: '4', mines: '8');
      expect(find.text('雷数不能超过 7'), findsOneWidget);
      expect(find.byKey(const Key('custom-submit')), findsOneWidget);
      expect(c.config, const GameConfig(width: 9, height: 9, totalMines: 10));
      await teardownGame(tester, c);
    });

    testWidgets('非整数输入被拒绝并给出对应提示', (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);
      await openCustomDialog(tester);

      await submitText(tester, width: 'abc', height: '9', mines: '10');
      expect(find.text('请输入整数宽度'), findsOneWidget);

      await submitText(tester, width: '9', height: 'x', mines: '10');
      expect(find.text('请输入整数高度'), findsOneWidget);

      await submitText(tester, width: '9', height: '9', mines: '1.5');
      expect(find.text('请输入整数雷数'), findsOneWidget);
      expect(find.byKey(const Key('custom-submit')), findsOneWidget);
      await teardownGame(tester, c);
    });

    testWidgets('接受最小极值 4×4 且最多 7 雷，并渲染为 64×64 棋盘', (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);
      await openCustomDialog(tester);

      await submitText(tester, width: '4', height: '4', mines: '7');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('custom-submit')), findsNothing);
      expect(c.config, const GameConfig(width: 4, height: 4, totalMines: 7));
      expect(c.activePreset, isNull);
      expect(c.status, GameStatus.ready);
      expect(c.board.width, 4);
      expect(c.board.height, 4);
      expect(c.board.totalMines, 7);
      expect(tester.getSize(find.byKey(const Key('board'))), const Size(64, 64));
      await teardownGame(tester, c);
    });

    testWidgets('接受最大极值 50×50 且恰好 2491 雷，并渲染为 800×800 棋盘',
        (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);
      await openCustomDialog(tester);

      await submitText(tester, width: '50', height: '50', mines: '2491');
      await tester.pumpAndSettle();

      expect(c.config, const GameConfig(width: 50, height: 50, totalMines: 2491));
      expect(c.activePreset, isNull);
      expect(tester.getSize(find.byKey(const Key('board'))), const Size(800, 800));
      await teardownGame(tester, c);
    });

    testWidgets('有进度时确认放弃后才应用新配置，取消则保持原局', (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);
      c.openCell(2, 2);
      await tester.pump();
      expect(c.hasUnsavedProgress, isTrue);

      // 取消：保持原配置与原盘面。
      await openCustomDialog(tester);
      await submitText(tester, width: '8', height: '8', mines: '10');
      await tester.pumpAndSettle();
      expect(find.text('放弃当前进度？'), findsOneWidget);
      await tester.tap(find.byKey(const Key('dialog-cancel')));
      await tester.pumpAndSettle();
      expect(c.config, const GameConfig(width: 9, height: 9, totalMines: 10));
      expect(c.status, GameStatus.playing);

      // 确认：应用新配置并清空进度。
      await openCustomDialog(tester);
      await submitText(tester, width: '8', height: '8', mines: '10');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dialog-confirm')));
      await tester.pumpAndSettle();
      expect(c.config, const GameConfig(width: 8, height: 8, totalMines: 10));
      expect(c.status, GameStatus.ready);
      expect(tester.getSize(find.byKey(const Key('board'))), const Size(128, 128));
      await teardownGame(tester, c);
    });

    testWidgets('取消按钮关闭弹窗且不改变配置', (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);
      await openCustomDialog(tester);

      await tester.enterText(find.byKey(const Key('custom-width')), '20');
      await tester.tap(find.byKey(const Key('custom-cancel')));
      await tester.pumpAndSettle();

      expect(find.text('自定义关卡'), findsNothing);
      expect(c.config, const GameConfig(width: 9, height: 9, totalMines: 10));
      await teardownGame(tester, c);
    });
  });
}
