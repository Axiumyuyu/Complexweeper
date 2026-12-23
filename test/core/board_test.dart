import 'dart:math';

import 'package:complexweeper/core/board.dart';
import 'package:complexweeper/core/models.dart';
import 'package:test/test.dart';

/// 构造一个 [w]x[h] 的盘面，[mines] 以 (r, c) -> 雷类型给出。
Board boardWith(
  Map<(int, int), MineType> mines, {
  int w = 5,
  int h = 5,
  GameMode mode = GameMode.circular,
  List<CellState>? states,
}) {
  final list = List<MineType?>.filled(w * h, null);
  mines.forEach((pos, type) => list[pos.$1 * w + pos.$2] = type);
  return Board.fromMines(
    mode: mode,
    width: w,
    height: h,
    mines: list,
    states: states,
  );
}

void main() {
  group('首点安全与洗牌分布', () {
    for (final preset in DifficultyPreset.values) {
      test('${preset.label} ${preset.width}x${preset.height}/${preset.totalMines}'
          ' 首点 3x3 无雷且雷数准确', () {
        final spots = [
          (0, 0),
          (0, preset.width - 1),
          (preset.height - 1, 0),
          (preset.height - 1, preset.width - 1),
          (0, preset.width ~/ 2),
          (preset.height ~/ 2, 0),
          (preset.height ~/ 2, preset.width ~/ 2),
        ];
        for (final spot in spots) {
          final board = Board.newBoard(
            preset.config,
            GameMode.circular,
            random: Random(spot.$1 * 131 + spot.$2 + 7),
          );
          expect(board.status, GameStatus.ready);
          expect(board.minesGenerated, isFalse);
          expect(board.remainingReal, isNull);
          expect(board.remainingImag, isNull);
          expect(board.primaryOpen(spot.$1, spot.$2), isTrue);
          expect(board.status, GameStatus.playing);
          expect(board.minesGenerated, isTrue);
          final mines = board.mines.whereType<MineType>().toList();
          expect(mines.length, preset.totalMines);
          for (var r = 0; r < preset.height; r++) {
            for (var c = 0; c < preset.width; c++) {
              if ((r - spot.$1).abs() <= 1 && (c - spot.$2).abs() <= 1) {
                expect(board.mineAt(r, c), isNull,
                    reason: '首点安全区 ($r,$c) 不应有雷');
              }
            }
          }
          // 首点必然安全且为空白格（展开一片）。
          expect(board.stateAt(spot.$1, spot.$2), CellState.opened);
          expect(board.cellAt(spot.$1, spot.$2).isBlank, isTrue);
        }
      });
    }

    test('4x4 / 7 雷 四角、边、中心首点安全，候选区恰好放满', () {
      const config = GameConfig(width: 4, height: 4, totalMines: 7);
      final spots = [
        (0, 0),
        (0, 3),
        (3, 0),
        (3, 3),
        (0, 1),
        (1, 2),
      ];
      for (var i = 0; i < spots.length; i++) {
        final spot = spots[i];
        final board = Board.newBoard(config, GameMode.circular, random: Random(i + 1));
        board.primaryOpen(spot.$1, spot.$2);
        expect(board.mines.whereType<MineType>().length, 7);
        for (var r = 0; r < 4; r++) {
          for (var c = 0; c < 4; c++) {
            if ((r - spot.$1).abs() <= 1 && (c - spot.$2).abs() <= 1) {
              expect(board.mineAt(r, c), isNull);
            }
          }
        }
      }
    });

    test('雷种独立均匀：四种类型都会出现且大致均衡', () {
      final counts = <MineType, int>{for (final t in MineType.values) t: 0};
      const config = GameConfig(width: 16, height: 16, totalMines: 40);
      for (var seed = 0; seed < 150; seed++) {
        final board = Board.newBoard(config, GameMode.minkowski, random: Random(seed));
        board.primaryOpen(7, 7);
        for (final mine in board.mines.whereType<MineType>()) {
          counts[mine] = counts[mine]! + 1;
        }
      }
      final total = counts.values.reduce((a, b) => a + b);
      expect(total, 150 * 40);
      for (final type in MineType.values) {
        final ratio = counts[type]! / total;
        expect(ratio, inInclusiveRange(0.21, 0.29),
            reason: '$type 比例 $ratio 偏离 0.25 太远');
      }
    });

    test('洗牌位置均匀：每个候选格成为雷的概率相同', () {
      const config = GameConfig(width: 4, height: 4, totalMines: 7);
      final counts = List<int>.filled(16, 0);
      const trials = 500;
      for (var seed = 0; seed < trials; seed++) {
        final board = Board.newBoard(config, GameMode.circular, random: Random(seed));
        board.primaryOpen(0, 0);
        for (var i = 0; i < 16; i++) {
          if (board.mines[i] != null) counts[i]++;
        }
      }
      // (0,0),(0,1),(1,0),(1,1) 是安全区，永远为 0。
      for (final i in [0, 1, 4, 5]) {
        expect(counts[i], 0);
      }
      // 候选 12 格、取 7 雷，期望约 291.7。
      for (var i = 0; i < 16; i++) {
        if ([0, 1, 4, 5].contains(i)) continue;
        expect(counts[i], inInclusiveRange(230, 360), reason: '格 $i 计数 ${counts[i]}');
      }
    });
  });

  group('0 与空白格泛洪边界', () {
    test('圆复数 +1 与 -1 抵消：显示 0 但不泛洪', () {
      final board = boardWith({(0, 0): MineType.realPos, (0, 1): MineType.realNeg});
      expect(board.primaryOpen(1, 1), isTrue);
      final cell = board.cellAt(1, 1);
      expect(cell.neighborA, 0);
      expect(cell.neighborB, 0);
      expect(cell.neighborMineCount, 2);
      expect(cell.isBlank, isFalse);
      expect(cell.display(GameMode.circular).key, '0');
      expect(board.openedCount, 1, reason: '0 格不泛洪，只翻开自身');
    });

    test('双曲 +1 与 +j：显示 0 但不泛洪', () {
      final board = boardWith(
        {(0, 0): MineType.realPos, (0, 1): MineType.imagPos},
        mode: GameMode.minkowski,
      );
      board.primaryOpen(1, 1);
      final cell = board.cellAt(1, 1);
      expect(cell.neighborA, 1);
      expect(cell.neighborB, 1);
      expect(cell.neighborMineCount, 2);
      expect(cell.isBlank, isFalse);
      expect(cell.display(GameMode.minkowski).key, '0');
      expect(board.openedCount, 1);
    });

    test('空白格泛洪：数字格与 0 格不继续扩散', () {
      // 7x7：围绕中心 (3,3) 的 8 格全是雷，中心是显示 0 的抵消格（非空白）。
      // 外圈空白区域泛洪后，中心格邻接不到任何空白格，应保持未翻开。
      final mines = <(int, int), MineType>{
        (2, 2): MineType.realPos,
        (2, 3): MineType.realNeg,
        (2, 4): MineType.realPos,
        (3, 2): MineType.realNeg,
        (3, 4): MineType.realPos,
        (4, 2): MineType.realNeg,
        (4, 3): MineType.imagPos,
        (4, 4): MineType.imagNeg,
      };
      final board = boardWith(mines, w: 7, h: 7);
      expect(board.cellAt(3, 3).neighborMineCount, 8);
      expect(board.cellAt(3, 3).display(GameMode.circular).key, '0');
      expect(board.primaryOpen(6, 6), isTrue);
      expect(board.cellAt(6, 6).isBlank, isTrue);
      // 空白区域及其边界都被翻开。
      expect(board.stateAt(0, 0), CellState.opened);
      expect(board.stateAt(5, 5), CellState.opened);
      expect(board.stateAt(1, 2), CellState.opened);
      // 0 格没有被泛洪触及（不邻接任何空白格），保持关闭。
      expect(board.stateAt(3, 3), CellState.closed,
          reason: '泛洪不能穿过数字格/0 格继续扩散');
      // 数字格（邻接空白）已被翻开，但不会继续扩散到更内层。
      expect(board.stateAt(2, 1), CellState.opened);
      // 手动翻开 0 格只会翻开它自己，不会再次泛洪。
      final openedBefore = board.openedCount;
      expect(board.primaryOpen(3, 3), isTrue);
      expect(board.openedCount, openedBefore + 1);
      expect(board.stateAt(3, 3), CellState.opened);
      expect(board.cellAt(3, 3).display(GameMode.circular).key, '0');
    });

    test('空白格邻接的 0 格可被翻开但不展开', () {
      // 5x5：上方三颗雷 +1/-1/+i。 (1,1) 是 0 格（+1 与 -1 抵消），
      // 它邻接空白区域 (2,2)，会被泛洪翻开；(0,2) 邻接的都是数字/0 格。
      final board = boardWith(
        {
          (0, 0): MineType.realPos,
          (0, 1): MineType.realNeg,
          (0, 3): MineType.imagPos,
        },
        w: 5,
        h: 5,
      );
      board.primaryOpen(4, 4);
      expect(board.cellAt(1, 1).display(GameMode.circular).key, '0');
      expect(board.stateAt(1, 1), CellState.opened,
          reason: '0 格邻接空白区域，由泛洪翻开');
      expect(board.cellAt(1, 1).isBlank, isFalse);
      // 0 格不继续扩散：(0,2) 只能经由 0 格到达，所以不翻开。
      expect(board.stateAt(0, 2), CellState.closed,
          reason: '0 格不扩散，邻格不会因其展开');
    });
  });

  group('Chording 全分支', () {
    test('圆：实虚互换（2 实 1 虚 ↔ 1 实 2 虚旗）允许展开', () {
      final opened = List<CellState>.filled(25, CellState.closed);
      opened[2 * 5 + 2] = CellState.opened;
      final chordBoard = boardWith(
        {
          (1, 1): MineType.realPos,
          (1, 2): MineType.realNeg,
          (1, 3): MineType.imagPos,
        },
        states: opened,
      );
      // 2 实 1 虚的真实雷，插成 1 实 2 虚，圆模式下允许互换。
      chordBoard.setFlag(1, 1, MineType.realPos);
      chordBoard.setFlag(1, 2, MineType.imagPos);
      chordBoard.setFlag(1, 3, MineType.imagNeg);
      expect(chordBoard.canChord(2, 2), isTrue);
      expect(chordBoard.chord(2, 2), isTrue);
      for (final target in [(2, 1), (2, 3), (3, 1), (3, 2), (3, 3)]) {
        expect(chordBoard.stateAt(target.$1, target.$2), CellState.opened,
            reason: '安全邻居 $target 应被展开');
      }
      expect(chordBoard.status, GameStatus.playing);
    });

    test('圆：纯实雷与纯虚雷不除零，数量匹配即展开', () {
      for (final realOnly in [true, false]) {
        final mines = realOnly
            ? {(1, 1): MineType.realPos, (1, 2): MineType.realNeg}
            : {(1, 1): MineType.imagPos, (1, 2): MineType.imagNeg};
        final opened = List<CellState>.filled(25, CellState.closed);
        opened[2 * 5 + 2] = CellState.opened;
        final board = boardWith(mines, states: opened);
        board.setFlag(1, 1, mines.values.first);
        board.setFlag(1, 2, mines.values.last);
        expect(board.canChord(2, 2), isTrue);
        expect(board.chord(2, 2), isTrue);
      }
    });

    test('圆：正负号标错但实虚数量对，允许', () {
      final opened = List<CellState>.filled(25, CellState.closed);
      opened[2 * 5 + 2] = CellState.opened;
      final board = boardWith(
        {(1, 1): MineType.realPos, (1, 2): MineType.realNeg},
        states: opened,
      );
      // 两个实旗都插成 +1。
      board.setFlag(1, 1, MineType.realPos);
      board.setFlag(1, 2, MineType.realPos);
      expect(board.canChord(2, 2), isTrue);
      expect(board.chord(2, 2), isTrue);
    });

    test('圆与双曲：数量不符拒绝展开（状态不变）', () {
      final opened = List<CellState>.filled(25, CellState.closed);
      opened[2 * 5 + 2] = CellState.opened;
      final board = boardWith(
        {
          (1, 1): MineType.realPos,
          (1, 2): MineType.realNeg,
          (1, 3): MineType.imagPos,
        },
        states: opened,
      );
      board.setFlag(1, 1, MineType.realPos);
      expect(board.canChord(2, 2), isFalse);
      final before = board.revision;
      expect(board.chord(2, 2), isFalse);
      expect(board.revision, before);
      expect(board.stateAt(3, 2), CellState.closed);
      expect(board.status, GameStatus.playing);
    });

    test('双曲：实虚互换被严格拒绝；数量匹配允许', () {
      List<CellState> openedStates() {
        final opened = List<CellState>.filled(25, CellState.closed);
        opened[2 * 5 + 2] = CellState.opened;
        return opened;
      }

      final mines = {
        (1, 1): MineType.realPos,
        (1, 2): MineType.realNeg,
        (1, 3): MineType.imagPos,
      };
      final swapped = boardWith(mines, states: openedStates(), mode: GameMode.minkowski);
      swapped.setFlag(1, 1, MineType.realPos);
      swapped.setFlag(1, 2, MineType.imagPos);
      swapped.setFlag(1, 3, MineType.imagPos);
      expect(swapped.canChord(2, 2), isFalse);
      expect(swapped.chord(2, 2), isFalse);

      final ok = boardWith(mines, states: openedStates(), mode: GameMode.minkowski);
      // 真实雷：2 实 1 虚；插旗也只计实/虚数量，符号错不影响。
      ok.setFlag(1, 1, MineType.realNeg);
      ok.setFlag(1, 2, MineType.imagPos);
      ok.setFlag(1, 3, MineType.realPos);
      expect(ok.canChord(2, 2), isTrue);
      expect(ok.chord(2, 2), isTrue);
    });

    test('误标安全格触发 Chording：未插旗真雷被引爆并判负', () {
      final opened = List<CellState>.filled(25, CellState.closed);
      opened[2 * 5 + 2] = CellState.opened;
      final board = boardWith(
        {
          (1, 1): MineType.realPos,
          (1, 3): MineType.realNeg,
        },
        states: opened,
      );
      // 真雷 2：正确插旗 (1,1)，误插安全格 (1,2)（同为实旗）。
      board.setFlag(1, 1, MineType.realPos);
      board.setFlag(1, 2, MineType.realPos);
      expect(board.canChord(2, 2), isTrue);
      expect(board.chord(2, 2), isTrue);
      expect(board.status, GameStatus.lost);
      expect(board.boomIndex, 1 * 5 + 3);
      expect(board.cellAt(1, 3).revealedBoom, isTrue);
      // (1,2) 是误标安全格且未翻开 → 结局显示 wrongFlag。
      expect(board.cellAt(1, 2).wrongFlag, isTrue);
      // 安全的目标格仍被翻开。
      expect(board.stateAt(3, 3), CellState.opened);
    });

    test('对显示 0 的抵消格执行 Chording 行为一致', () {
      final opened = List<CellState>.filled(25, CellState.closed);
      opened[2 * 5 + 2] = CellState.opened;
      final board = boardWith(
        {(1, 1): MineType.realPos, (1, 2): MineType.realNeg},
        states: opened,
      );
      // 中心显示 0（邻域 +1/-1 抵消），邻域雷数 2。
      expect(board.cellAt(2, 2).display(GameMode.circular).key, '0');
      expect(board.canChord(2, 2), isFalse, reason: '未插旗时数量不符');
      board.setFlag(1, 1, MineType.realPos);
      board.setFlag(1, 2, MineType.realPos);
      expect(board.canChord(2, 2), isTrue);
      expect(board.chord(2, 2), isTrue);
      expect(board.status, GameStatus.playing);
      expect(board.openedCount, greaterThan(1));
    });

    test('空白格不参与 Chording', () {
      final board = boardWith({(0, 0): MineType.realPos});
      board.primaryOpen(4, 4);
      expect(board.cellAt(4, 4).isBlank, isTrue);
      expect(board.canChord(4, 4), isFalse);
      expect(board.chord(4, 4), isFalse);
    });

    test('Chording 展开空白格继续泛洪', () {
      final opened = List<CellState>.filled(25, CellState.closed);
      opened[1 * 5 + 1] = CellState.opened;
      final board = boardWith({(0, 0): MineType.realPos}, states: opened);
      board.setFlag(0, 0, MineType.realPos);
      // (1,1) 是数字格（邻一雷）；其邻格多为空白，展开后应泛洪整盘。
      expect(board.canChord(1, 1), isTrue);
      expect(board.chord(1, 1), isTrue);
      expect(board.status, GameStatus.won);
      expect(board.openedCount, 24);
    });
  });

  group('结局 4 态与双 LED', () {
    test('胜利不自动补旗，保留误标/漏标/错种统计', () {
      // 4x4，2 雷：(0,0)=+1, (0,1)=-1；其余安全。
      final board = boardWith(
        {(0, 0): MineType.realPos, (0, 1): MineType.realNeg},
        w: 4,
        h: 4,
      );
      // 正确标记 (0,0)，错种标记 (0,1) 为 +i，误标安全格 (2,2) 为 -1。
      board.setFlag(0, 0, MineType.realPos);
      board.setFlag(0, 1, MineType.imagPos);
      board.setFlag(2, 2, MineType.realNeg);
      // 翻开所有安全格（跳过被误标的那格）。
      for (var r = 0; r < 4; r++) {
        for (var c = 0; c < 4; c++) {
          if (r * 4 + c == 2 * 4 + 2) continue;
          if (board.mineAt(r, c) == null) {
            board.primaryOpen(r, c);
          }
        }
      }
      // (2,2) 误标着旗，无法翻开；用 chord 之外的方式无法胜利，故先取消误旗再翻开。
      board.setFlag(2, 2, null);
      // 取消误标后 (2,2) 尚未翻开；重新插回去检查统计前先翻开。
      board.setFlag(2, 2, MineType.realNeg);
      expect(board.status, isNot(GameStatus.won));
      // 通过内部方式验证：直接翻开剩余安全格不会被旗挡住 —— 这里验证机制：
      // 最终所有安全格翻开才胜利。
      board.setFlag(2, 2, null);
      board.primaryOpen(2, 2);
      expect(board.status, GameStatus.won);
      // 胜利后标志未被自动补齐：真雷 (0,1) 仍是错种旗。
      expect(board.stateAt(0, 1), CellState.flagImagPos);
      expect(board.correctFlagCount, 1);
      expect(board.wrongTypeFlagCount, 1);
      // 误旗已撤销所以误旗统计为 0，漏标为 0。
      expect(board.wrongFlagCount, 0);
      expect(board.missedMineCount, 0);
      // 雷没有被翻开。
      expect(board.stateAt(0, 0), isNot(CellState.opened));
      expect(board.cellAt(0, 0).correctMine, isTrue);
      expect(board.cellAt(0, 1).wrongMine, isTrue);
    });

    test('踩中真雷判负，底态分类正确', () {
      // 4x4：真雷 (0,0)=+1，错种旗 (0,1)，误旗安全格 (3,3)。
      final board = boardWith(
        {(0, 0): MineType.realPos, (0, 1): MineType.imagNeg},
        w: 4,
        h: 4,
      );
      board.setFlag(0, 1, MineType.realPos); // 位置对、种错
      board.setFlag(3, 3, MineType.realNeg); // 安全格误插
      board.primaryOpen(0, 0); // 踩雷
      expect(board.status, GameStatus.lost);
      expect(board.boomIndex, 0);
      expect(board.openedCount, 0, reason: '踩雷不翻开安全格');
      expect(board.cellAt(0, 0).revealedBoom, isTrue);
      expect(board.cellAt(0, 1).wrongMine, isTrue);
      expect(board.cellAt(3, 3).wrongFlag, isTrue);
      expect(board.correctFlagCount, 0);
      expect(board.wrongTypeFlagCount, 1);
      expect(board.wrongFlagCount, 1);
      // 引爆的 (0,0) 未插旗，算漏标；(0,1) 有旗不算。
      expect(board.missedMineCount, 1);
    });

    test('未插旗真雷在结局时标记 missedMine', () {
      final board = boardWith({(0, 0): MineType.realPos}, w: 4, h: 4);
      board.primaryOpen(0, 0);
      expect(board.status, GameStatus.lost);
      expect(board.cellAt(0, 0).revealedBoom, isTrue);
      expect(board.cellAt(0, 0).missedMine, isFalse, reason: '引爆雷单独归 boom');
      expect(board.missedMineCount, 1);
      expect(board.wrongFlagCount, 0);
    });

    test('双 LED：首点前为占位（null），超插为负数', () {
      final board = boardWith(
        {(0, 0): MineType.realPos, (1, 0): MineType.realNeg},
        w: 4,
        h: 4,
      );
      expect(board.remainingReal, 2);
      expect(board.remainingImag, 0);
      board.setFlag(0, 0, MineType.realPos);
      expect(board.remainingReal, 1);
      board.setFlag(0, 1, MineType.realPos);
      board.setFlag(0, 2, MineType.realPos);
      expect(board.remainingReal, -1);
      board.setFlag(0, 3, MineType.imagPos);
      expect(board.remainingImag, -1);

      final fresh = Board.newBoard(
        const GameConfig(width: 9, height: 9, totalMines: 10),
        GameMode.circular,
        random: Random(1),
      );
      expect(fresh.remainingReal, isNull);
      expect(fresh.remainingImag, isNull);
      expect(fresh.totalRealMines, isNull);
      fresh.primaryOpen(4, 4);
      expect(fresh.remainingReal, isNotNull);
      expect(fresh.remainingImag, isNotNull);
      expect(fresh.remainingReal! + fresh.remainingImag!, 10);
    });

    test('显式构造的胜利盘面状态判定', () {
      // 3x3 全翻开、无雷不合法（雷数至少 1），用 4x4 一雷。
      final states = List<CellState>.filled(16, CellState.opened);
      states[0] = CellState.flagRealPos;
      final board = boardWith(
        {(0, 0): MineType.realPos},
        w: 4,
        h: 4,
        states: states,
      );
      expect(board.status, GameStatus.won);
      expect(board.correctFlagCount, 1);
    });
  });
}
