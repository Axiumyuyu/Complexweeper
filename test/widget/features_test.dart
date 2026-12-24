/// 固定视图、玩法说明、四位数计时与桌面工具栏是否生效的测试。
library;

import 'package:complexweeper/app/game_controller.dart';
import 'package:complexweeper/core/models.dart';
import 'package:complexweeper/ui/dialogs.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  group('计时器', () {
    test('显示四位数，不足补零', () async {
      final c = makeController();
      addTearDown(c.dispose);
      await c.initialized;
      expect(c.timerText, '0000');
      c.openCell(4, 4);
      c.tick(seconds: 5);
      expect(c.timerText, '0005');
      c.tick(seconds: 999);
      expect(c.timerText, '1004');
      c.tick(seconds: 98995);
      expect(c.timerText, '99999');
    });
  });

  group('固定视图按钮', () {
    testWidgets('点击后禁止拖动缩放，再点恢复', (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);

      InteractiveViewer viewer() => tester.widget<InteractiveViewer>(
            find.byType(InteractiveViewer),
          );
      expect(viewer().panEnabled, isTrue);
      expect(viewer().scaleEnabled, isTrue);

      await tester.tap(find.byKey(const Key('pin-view')));
      await tester.pump();
      expect(viewer().panEnabled, isFalse);
      expect(viewer().scaleEnabled, isFalse);
      expect(
        tester.widget<IconButton>(find.byKey(const Key('pin-view'))).isSelected,
        isTrue,
      );

      await tester.tap(find.byKey(const Key('pin-view')));
      await tester.pump();
      expect(viewer().panEnabled, isTrue);
      expect(viewer().scaleEnabled, isTrue);

      await teardownGame(tester, c);
    });
  });

  group('玩法说明弹窗', () {
    testWidgets('圆复数模式显示对应说明与仓库链接', (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);

      await tester.tap(find.byKey(const Key('menu-help')));
      await tester.pumpAndSettle();

      expect(find.text('圆复数玩法说明'), findsOneWidget);
      expect(find.textContaining('Q = a² + b²'), findsOneWidget);
      expect(find.textContaining('圆复数：周围实旗数'), findsOneWidget);
      expect(find.byKey(const Key('repo-link')), findsOneWidget);
      expect(find.text(kRepositoryUrl), findsOneWidget);

      await tester.tap(find.byKey(const Key('rules-close')));
      await tester.pumpAndSettle();
      expect(find.text('圆复数玩法说明'), findsNothing);
      await teardownGame(tester, c);
    });

    testWidgets('双曲模式说明随模式变化', (tester) async {
      final c = makeController(mode: GameMode.minkowski);
      await pumpGamePage(tester, c);

      await tester.tap(find.byKey(const Key('menu-help')));
      await tester.pumpAndSettle();

      expect(find.text('双曲玩法说明'), findsOneWidget);
      expect(find.textContaining('Q = a² − b²'), findsOneWidget);
      expect(find.textContaining('√(−Q)j'), findsOneWidget);
      expect(find.textContaining('双曲：周围实旗数'), findsOneWidget);
      await tester.tap(find.byKey(const Key('rules-close')));
      await tester.pumpAndSettle();
      await teardownGame(tester, c);
    });

    testWidgets('点击仓库链接调用外部打开', (tester) async {
      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      String? launched;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async {
          if (call.method == 'launch') {
            launched = (call.arguments as Map)['url'] as String?;
            return true;
          }
          return null;
        },
      );
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null));

      final c = makeController();
      await pumpGamePage(tester, c);
      await tester.tap(find.byKey(const Key('menu-help')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('repo-link')));
      await tester.pumpAndSettle();

      expect(launched, kRepositoryUrl);
      await teardownGame(tester, c);
    });
  });

  group('桌面端底部工具', () {
    testWidgets('选中旗工具后鼠标左键插旗，再点取消', (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);

      await tester.tap(find.byKey(const Key('tool-realPos')));
      await tester.pump();
      expect(c.tool, Tool.realPos);

      await mouseClick(tester, cellCenter(tester, 4, 4), kPrimaryButton);
      expect(c.board.stateAt(4, 4), CellState.flagRealPos);
      expect(c.status, GameStatus.ready);

      await mouseClick(tester, cellCenter(tester, 4, 4), kPrimaryButton);
      expect(c.board.stateAt(4, 4), CellState.closed);

      await tester.tap(find.byKey(const Key('tool-imagPos')));
      await tester.pump();
      await mouseClick(tester, cellCenter(tester, 4, 4), kPrimaryButton);
      expect(c.board.stateAt(4, 4), CellState.flagImagPos);

      // 切回翻格工具后左键恢复翻开（已插旗的格子仍被忽略）。
      await tester.tap(find.byKey(const Key('tool-open')));
      await tester.pump();
      await mouseClick(tester, cellCenter(tester, 4, 4), kPrimaryButton);
      expect(c.board.stateAt(4, 4), CellState.flagImagPos);
      await mouseClick(tester, cellCenter(tester, 4, 3), kPrimaryButton);
      expect(c.board.stateAt(4, 3), CellState.opened);
      await teardownGame(tester, c);
    });

    testWidgets('选中旗工具后左键点已翻开数字格触发 Chording', (tester) async {
      final c = makeController(board: chordBoard());
      await pumpGamePage(tester, c);
      await tester.tap(find.byKey(const Key('tool-realPos')));
      await tester.pump();

      await mouseClick(tester, cellCenter(tester, 2, 2), kPrimaryButton);
      expect(c.board.stateAt(3, 3), CellState.opened);
      expect(c.board.stateAt(1, 1), CellState.flagRealPos);
      expect(c.board.stateAt(1, 3), CellState.flagRealPos);
      await teardownGame(tester, c);
    });

    testWidgets('桌面右键循环切旗不受工具影响', (tester) async {
      final c = makeController();
      await pumpGamePage(tester, c);
      await tester.tap(find.byKey(const Key('tool-realNeg')));
      await tester.pump();

      await mouseClick(tester, cellCenter(tester, 4, 4), kSecondaryButton);
      expect(c.board.stateAt(4, 4), CellState.flagRealPos);
      await mouseClick(tester, cellCenter(tester, 4, 4), kSecondaryButton);
      expect(c.board.stateAt(4, 4), CellState.flagRealNeg);
      await teardownGame(tester, c);
    });
  });

  group('窄屏布局', () {
    testWidgets('360 宽下顶栏与底栏不溢出', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final c = makeController();
      await pumpGamePage(tester, c);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('menu-help')), findsOneWidget);
      expect(find.byKey(const Key('pin-view')), findsOneWidget);
      await teardownGame(tester, c);
    });
  });
}
