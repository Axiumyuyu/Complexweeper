import 'dart:convert';
import 'dart:math';

import 'package:complexweeper/core/board.dart';
import 'package:complexweeper/core/models.dart';
import 'package:complexweeper/core/save_codec.dart';
import 'package:test/test.dart';

Board sampleBoard() {
  final board = Board.newBoard(
    const GameConfig(width: 9, height: 9, totalMines: 10),
    GameMode.minkowski,
    random: Random(42),
  );
  board.primaryOpen(4, 4);
  board.cycleFlag(0, 0);
  board.cycleFlag(0, 1);
  board.cycleFlag(0, 2);
  board.cycleFlag(0, 3);
  return board;
}

void main() {
  group('存档序列化闭环', () {
    test('未结束对局 encode→decode 状态完全等价', () {
      final board = sampleBoard();
      final json = SaveCodec.encode(board, 37);
      final decoded = SaveCodec.decode(json);
      expect(decoded.mode, board.mode);
      expect(decoded.config, board.config);
      expect(decoded.minesGenerated, isTrue);
      expect(decoded.elapsedSeconds, 37);
      expect(decoded.status, board.status);
      expect(decoded.mines, board.mines);
      expect(decoded.states, board.states);

      final restored = SaveCodec.decodeBoard(json);
      expect(restored.mode, board.mode);
      expect(restored.config, board.config);
      expect(restored.status, board.status);
      expect(restored.mines, board.mines);
      expect(restored.states, board.states);
      expect(restored.remainingReal, board.remainingReal);
      expect(restored.remainingImag, board.remainingImag);
      expect(restored.revision, isNot(board.revision)); // 新对象
      // 恢复后继续操作不崩溃，结果一致。
      final a = restored.primaryOpen(8, 8);
      final b = board.primaryOpen(8, 8);
      expect(a, b);
      expect(restored.states, board.states);
    });

    test('首点前（ready，未布雷）存档往返', () {
      final board = Board.newBoard(
        const GameConfig(width: 5, height: 6, totalMines: 4),
        GameMode.circular,
        random: Random(1),
      );
      final json = SaveCodec.encode(board, 0);
      final restored = SaveCodec.decodeBoard(json);
      expect(restored.status, GameStatus.ready);
      expect(restored.minesGenerated, isFalse);
      expect(restored.mines.every((m) => m == null), isTrue);
      expect(restored.remainingReal, isNull);
      expect(restored.remainingImag, isNull);
      final restoredFromReady = Board.restore(
        mode: GameMode.circular,
        config: const GameConfig(width: 5, height: 6, totalMines: 4),
        minesGenerated: false,
        mines: restored.mines,
        states: restored.states,
        status: GameStatus.ready,
      );
      expect(restoredFromReady.primaryOpen(2, 2), isTrue);
      expect(restoredFromReady.mines.whereType<MineType>().length, 4);
    });

    test('JSON 结构包含规定字段', () {
      final board = sampleBoard();
      final map = jsonDecode(SaveCodec.encode(board, 12)) as Map<String, Object?>;
      expect(map['schemaVersion'], 1);
      expect(map['mode'], 'minkowski');
      expect(map['width'], 9);
      expect(map['height'], 9);
      expect(map['totalMines'], 10);
      expect(map['minesGenerated'], true);
      expect(map['elapsedSeconds'], 12);
      expect(map['status'], 'playing');
      expect((map['cells'] as List).length, 81);
      expect((map['cells'] as List).first, isA<List>());
    });

    test('已结束对局拒绝保存', () {
      final board = Board.fromMines(
        mode: GameMode.circular,
        width: 4,
        height: 4,
        mines: List<MineType?>.generate(16, (i) => i == 0 ? MineType.realPos : null),
        states: List<CellState>.generate(16, (i) => i == 0 ? CellState.opened : CellState.closed),
      );
      // 直接构造一个 lost 盘面。
      final lost = Board.fromMines(
        mode: GameMode.circular,
        width: 4,
        height: 4,
        mines: List<MineType?>.generate(16, (i) => i == 0 ? MineType.realPos : null),
      );
      lost.primaryOpen(0, 0);
      expect(lost.status, GameStatus.lost);
      expect(() => SaveCodec.encode(lost, 3), throwsA(isA<SaveFormatException>()));
      expect(board.status, isNot(GameStatus.lost));
    });
  });

  group('损坏数据优雅降级', () {
    test('非法 JSON、错误版本、缺失字段', () {
      expect(() => SaveCodec.decode('not json'), throwsA(isA<SaveFormatException>()));
      expect(() => SaveCodec.decode('[]'), throwsA(isA<SaveFormatException>()));
      expect(() => SaveCodec.decode('{}'), throwsA(isA<SaveFormatException>()));
      expect(
        () => SaveCodec.decode(jsonEncode({
          'schemaVersion': 2,
          'mode': 'circular',
          'width': 4,
          'height': 4,
          'totalMines': 1,
          'minesGenerated': false,
          'elapsedSeconds': 0,
          'status': 'ready',
          'cells': List.generate(16, (_) => [null, 0]),
        })),
        throwsA(isA<SaveFormatException>()),
      );
    });

    test('尺寸 3 / 51、雷数超限、计数不符被拒绝', () {
      final base = jsonDecode(SaveCodec.encode(sampleBoard(), 5)) as Map<String, dynamic>;

      Map<String, dynamic> mutated(void Function(Map<String, dynamic>) f) {
        final copy = jsonDecode(jsonEncode(base)) as Map<String, dynamic>;
        f(copy);
        return copy;
      }

      expect(() => SaveCodec.decode(jsonEncode(mutated((m) => m['width'] = 3))),
          throwsA(isA<SaveFormatException>()));
      expect(() => SaveCodec.decode(jsonEncode(mutated((m) => m['height'] = 51))),
          throwsA(isA<SaveFormatException>()));
      expect(
          () => SaveCodec.decode(jsonEncode(mutated((m) => m['totalMines'] = 999))),
          throwsA(isA<SaveFormatException>()));
      // cells 长度与尺寸不符。
      expect(
          () => SaveCodec.decode(jsonEncode(mutated((m) => (m['cells'] as List).removeLast()))),
          throwsA(isA<SaveFormatException>()));
      // 雷数与声明不符。
      expect(() => SaveCodec.decode(jsonEncode(mutated((m) {
            (m['cells'] as List)[0] = [0, 0];
          }))), throwsA(isA<SaveFormatException>()));
      // 未知模式。
      expect(() => SaveCodec.decode(jsonEncode(mutated((m) => m['mode'] = 'quat'))),
          throwsA(isA<SaveFormatException>()));
      // 已结束状态不允许恢复。
      expect(() => SaveCodec.decode(jsonEncode(mutated((m) => m['status'] = 'won'))),
          throwsA(isA<SaveFormatException>()));
      // 未布雷却有雷。
      expect(() => SaveCodec.decode(jsonEncode(mutated((m) {
            m['minesGenerated'] = false;
            ((m['cells'] as List)[0] as List)[0] = 0;
          }))), throwsA(isA<SaveFormatException>()));
      // 已翻开格子上有雷：找一颗真实的雷格并把它改成“已翻开”。
      final mineIndex = (base['cells'] as List)
          .indexWhere((cell) => (cell as List)[0] != null);
      expect(mineIndex, greaterThanOrEqualTo(0));
      expect(() => SaveCodec.decode(jsonEncode(mutated((m) {
            ((m['cells'] as List)[mineIndex] as List)[1] = 1;
          }))), throwsA(isA<SaveFormatException>()));
    });

    test('超长字段类型错误也走 SaveFormatException', () {
      final base = jsonDecode(SaveCodec.encode(sampleBoard(), 5)) as Map<String, dynamic>;
      base['elapsedSeconds'] = 'five';
      expect(() => SaveCodec.decode(jsonEncode(base)), throwsA(isA<SaveFormatException>()));
      final base2 = jsonDecode(SaveCodec.encode(sampleBoard(), 5)) as Map<String, dynamic>;
      base2['minesGenerated'] = 1;
      expect(() => SaveCodec.decode(jsonEncode(base2)), throwsA(isA<SaveFormatException>()));
    });
  });
}
