/// 棋盘：懒布雷、首点安全、泛洪、Chording、胜负与结局判定。
///
/// 这个文件是纯 Dart，不引入 Flutter。
library;

import 'dart:math';

import 'models.dart';

/// 棋盘上的一个格子，包含索引与坐标的便捷访问。
class Board {
  Board._(this.config, this.mode, this._random)
      : _mines = List<MineType?>.filled(config.width * config.height, null),
        _states =
            List<CellState>.filled(config.width * config.height, CellState.closed),
        _neighborA = List<int>.filled(config.width * config.height, 0),
        _neighborB = List<int>.filled(config.width * config.height, 0),
        _neighborMineCount =
            List<int>.filled(config.width * config.height, 0);

  /// 新建一局，尚未布雷（[status] == ready）。
  factory Board.newBoard(GameConfig config, GameMode mode, {Random? random}) {
    final errors = config.validate();
    if (errors.isNotEmpty) {
      throw ArgumentError('invalid config: ${errors.join('; ')}');
    }
    return Board._(config, mode, random);
  }

  /// 用给定雷布局构造棋盘（供测试与读档使用）。
  ///
  /// [mines] 长度必须等于 width*height；null 表示安全格。
  factory Board.fromMines({
    required GameMode mode,
    required int width,
    required int height,
    required List<MineType?> mines,
    List<CellState>? states,
    GameStatus status = GameStatus.playing,
    int? boomIndex,
    Random? random,
  }) {
    if (mines.length != width * height) {
      throw ArgumentError('mines length ${mines.length} != ${width * height}');
    }
    final mineCount = mines.whereType<MineType>().length;
    final config = GameConfig(
      width: width,
      height: height,
      totalMines: mineCount,
    );
    final board = Board._(config, mode, random);
    board._mines.setAll(0, mines);
    if (states != null) {
      if (states.length != mines.length) {
        throw ArgumentError('states length ${states.length} != ${mines.length}');
      }
      board._states.setAll(0, states);
    }
    board._minesGenerated = true;
    board._status = status;
    board._boomIndex = boomIndex;
    board._recomputeDerived();
    return board;
  }

  /// 从存档数据恢复。只允许 ready / playing。
  factory Board.restore({
    required GameMode mode,
    required GameConfig config,
    required bool minesGenerated,
    required List<MineType?> mines,
    required List<CellState> states,
    required GameStatus status,
    Random? random,
  }) {
    if (status != GameStatus.ready && status != GameStatus.playing) {
      throw ArgumentError('only unfinished games can be restored, got $status');
    }
    final errors = config.validate();
    if (errors.isNotEmpty) {
      throw ArgumentError('invalid config: ${errors.join('; ')}');
    }
    if (mines.length != config.width * config.height ||
        states.length != config.width * config.height) {
      throw ArgumentError('cells length mismatch');
    }
    final board = Board._(config, mode, random);
    board._mines.setAll(0, mines);
    board._states.setAll(0, states);
    board._minesGenerated = minesGenerated;
    board._status = status;
    board._recomputeDerived();
    return board;
  }

  final GameConfig config;
  final GameMode mode;
  final Random? _random;

  final List<MineType?> _mines;
  final List<CellState> _states;
  final List<int> _neighborA;
  final List<int> _neighborB;
  final List<int> _neighborMineCount;

  bool _minesGenerated = false;
  GameStatus _status = GameStatus.ready;
  int? _boomIndex;
  int _openedCount = 0;
  int _flagRealCount = 0;
  int _flagImagCount = 0;
  int _totalRealMines = 0;
  int _totalImagMines = 0;
  int _revision = 0;

  int get width => config.width;
  int get height => config.height;
  int get totalMines => config.totalMines;
  int get length => width * height;

  bool get minesGenerated => _minesGenerated;
  GameStatus get status => _status;
  bool get isOver => _status == GameStatus.won || _status == GameStatus.lost;

  /// 被踩中 / 引爆的雷的索引；未失败时为 null。
  int? get boomIndex => _boomIndex;

  /// 已翻开的格子数（只计安全格）。
  int get openedCount => _openedCount;

  /// 剩余需要翻开的安全格数。
  int get remainingSafeCells => width * height - totalMines - _openedCount;

  /// 当前已插的实旗、虚旗数量（含首点前）。
  int get flagRealCount => _flagRealCount;
  int get flagImagCount => _flagImagCount;

  /// 真实实雷、虚雷总数；未布雷时为 null。
  int? get totalRealMines => _minesGenerated ? _totalRealMines : null;
  int? get totalImagMines => _minesGenerated ? _totalImagMines : null;

  /// 剩余实雷数（可负）；未布雷时为 null（UI 显示占位）。
  int? get remainingReal =>
      _minesGenerated ? _totalRealMines - _flagRealCount : null;

  /// 剩余虚雷数（可负）；未布雷时为 null（UI 显示占位）。
  int? get remainingImag =>
      _minesGenerated ? _totalImagMines - _flagImagCount : null;

  /// 每次有效变更递增，渲染层可用于 shouldRepaint。
  int get revision => _revision;

  /// 盘面中所有雷的只读视图。
  List<MineType?> get mines => List.unmodifiable(_mines);

  /// 盘面中所有格子状态的只读视图。
  List<CellState> get states => List.unmodifiable(_states);

  bool inBounds(int r, int c) => r >= 0 && r < height && c >= 0 && c < width;

  int indexOf(int r, int c) => r * width + c;

  /// 给定索引的雷类型；安全格或未布雷为 null。
  MineType? mineAt(int r, int c) => _mines[indexOf(r, c)];

  /// 给定索引的格子状态。
  CellState stateAt(int r, int c) => _states[indexOf(r, c)];

  /// 给定坐标的格子视图。越界抛 [RangeError]。
  Cell cellAt(int r, int c) => cellAtIndex(indexOf(r, c));

  /// 给定索引的格子视图。
  Cell cellAtIndex(int i) {
    RangeError.checkValidIndex(i, _states, 'index');
    final state = _states[i];
    final mine = _mines[i];
    final ended = isOver;
    var correct = false;
    var wrongMine = false;
    var wrongFlag = false;
    var missed = false;
    var boom = false;
    if (ended) {
      if (mine != null) {
        final flag = state.flagType;
        if (flag != null) {
          if (flag == mine) {
            correct = true;
          } else {
            wrongMine = true;
          }
        } else if (i == _boomIndex) {
          boom = true;
        } else {
          missed = true;
        }
      } else if (state.hasFlag) {
        wrongFlag = true;
      }
    }
    return Cell(
      state: state,
      mine: mine,
      neighborA: _neighborA[i],
      neighborB: _neighborB[i],
      neighborMineCount: _neighborMineCount[i],
      revealedBoom: boom,
      correctMine: correct,
      wrongMine: wrongMine,
      wrongFlag: wrongFlag,
      missedMine: missed,
    );
  }

  Iterable<int> _neighbors(int i) sync* {
    final r = i ~/ width;
    final c = i % width;
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final nr = r + dr;
        final nc = c + dc;
        if (nr < 0 || nr >= height || nc < 0 || nc >= width) continue;
        yield nr * width + nc;
      }
    }
  }

  List<int> _neighborList(int i) => _neighbors(i).toList(growable: false);

  /// 复算邻域净和、已翻开数、旗数与雷总数。
  void _recomputeDerived() {
    final n = width * height;
    for (var i = 0; i < n; i++) {
      _neighborA[i] = 0;
      _neighborB[i] = 0;
      _neighborMineCount[i] = 0;
    }
    var realTotal = 0;
    var imagTotal = 0;
    for (var i = 0; i < n; i++) {
      final mine = _mines[i];
      if (mine == null) continue;
      if (mine.imaginary) {
        imagTotal++;
      } else {
        realTotal++;
      }
      for (final j in _neighbors(i)) {
        _neighborMineCount[j]++;
        if (mine.imaginary) {
          _neighborB[j] += mine.sign;
        } else {
          _neighborA[j] += mine.sign;
        }
      }
    }
    _totalRealMines = realTotal;
    _totalImagMines = imagTotal;
    var opened = 0;
    var flagReal = 0;
    var flagImag = 0;
    for (var i = 0; i < n; i++) {
      final state = _states[i];
      if (state == CellState.opened) {
        if (_mines[i] == null) opened++;
      } else {
        final flag = state.flagType;
        if (flag != null) {
          if (flag.imaginary) {
            flagImag++;
          } else {
            flagReal++;
          }
        }
      }
    }
    _openedCount = opened;
    _flagRealCount = flagReal;
    _flagImagCount = flagImag;
    if (_minesGenerated && _openedCount == n - totalMines && _status != GameStatus.lost) {
      _status = GameStatus.won;
    }
  }

  /// 在 [firstIndex] 首次翻开时布雷。
  ///
  /// 首点及其 3x3 邻域（边界内）无雷；其余格用 Fisher-Yates 选取。
  /// 每颗雷类型独立均匀（各 25%）。
  void placeMines(int firstIndex, {Random? random}) {
    if (_minesGenerated) return;
    RangeError.checkValidIndex(firstIndex, _mines, 'firstIndex');
    final rng = random ?? _random ?? Random();
    final n = width * height;
    final fr = firstIndex ~/ width;
    final fc = firstIndex % width;
    final safe = List<bool>.filled(n, false);
    for (var i = 0; i < n; i++) {
      final r = i ~/ width;
      final c = i % width;
      safe[i] = (r - fr).abs() <= 1 && (c - fc).abs() <= 1;
    }
    final candidates = <int>[
      for (var i = 0; i < n; i++)
        if (!safe[i]) i,
    ];
    final minesToPlace = totalMines;
    if (minesToPlace > candidates.length) {
      throw StateError(
        'cannot place $minesToPlace mines outside safe zone '
        '(only ${candidates.length} candidates)',
      );
    }
    // 部分 Fisher-Yates：前 minesToPlace 个位置即为雷格。
    for (var i = 0; i < minesToPlace; i++) {
      final j = i + rng.nextInt(candidates.length - i);
      final tmp = candidates[i];
      candidates[i] = candidates[j];
      candidates[j] = tmp;
      final idx = candidates[i];
      // 0..3 均匀映射到四种雷。
      _mines[idx] = MineType.values[rng.nextInt(4)];
    }
    _minesGenerated = true;
    _status = GameStatus.playing;
    _recomputeDerived();
    _revision++;
  }

  /// 左键翻开。已插旗 / 已翻开 / 已结束时不产生变化并返回 false。
  bool primaryOpen(int r, int c) {
    if (!inBounds(r, c)) return false;
    if (isOver) return false;
    final i = indexOf(r, c);
    final state = _states[i];
    if (state == CellState.opened || state.hasFlag) return false;
    if (!_minesGenerated) {
      placeMines(i, random: _random);
    }
    final mine = _mines[i];
    if (mine != null) {
      _states[i] = CellState.opened;
      _boomIndex = i;
      _status = GameStatus.lost;
      _revision++;
      return true;
    }
    _revealSafe(i);
    _afterChange();
    return true;
  }

  /// 翻开该格周围所有未插旗且未翻开的格子（Chording）。
  ///
  /// 返回是否发生了有效变化。判定不满足时不改变任何状态。
  bool chord(int r, int c) {
    if (!inBounds(r, c)) return false;
    if (isOver) return false;
    final i = indexOf(r, c);
    if (_states[i] != CellState.opened) return false;
    // 空白格（周围真实雷数为 0）不参与 Chording；显示为 0 的抵消格可以。
    if (_neighborMineCount[i] == 0) return false;
    final neighbors = _neighborList(i);
    var realMines = 0;
    var imagMines = 0;
    var realFlags = 0;
    var imagFlags = 0;
    for (final j in neighbors) {
      final mine = _mines[j];
      if (mine != null) {
        if (mine.imaginary) {
          imagMines++;
        } else {
          realMines++;
        }
      }
      final flag = _states[j].flagType;
      if (flag != null) {
        if (flag.imaginary) {
          imagFlags++;
        } else {
          realFlags++;
        }
      }
    }
    final matches = mode == GameMode.circular
        ? (realFlags == realMines && imagFlags == imagMines) ||
            (realFlags == imagMines && imagFlags == realMines)
        : realFlags == realMines && imagFlags == imagMines;
    if (!matches) return false;

    final targets = <int>[
      for (final j in neighbors)
        if (_states[j] == CellState.closed) j,
    ];
    if (targets.isEmpty) return false;

    var mineTarget = -1;
    for (final j in targets) {
      if (_mines[j] != null) {
        mineTarget = j;
        break;
      }
    }
    if (mineTarget >= 0) {
      // 先翻开所有安全目标（以及它们触发的泛洪），再引爆第一颗未标真雷。
      for (final j in targets) {
        if (_mines[j] == null) {
          _revealSafe(j);
        }
      }
      _states[mineTarget] = CellState.opened;
      _boomIndex = mineTarget;
      _status = GameStatus.lost;
      _revision++;
      return true;
    }
    final before = _openedCount;
    for (final j in targets) {
      _revealSafe(j);
    }
    if (_openedCount == before) return false;
    _afterChange();
    return true;
  }

  /// 在未翻开格上循环旗帜：无 → +1 → -1 → +i → -i → 无。
  ///
  /// 已翻开的格子和已结束的对局不产生变化并返回 false。
  bool cycleFlag(int r, int c) {
    if (!inBounds(r, c)) return false;
    if (isOver) return false;
    final i = indexOf(r, c);
    final state = _states[i];
    if (state == CellState.opened) return false;
    final next = switch (state) {
      CellState.closed => CellState.flagRealPos,
      CellState.flagRealPos => CellState.flagRealNeg,
      CellState.flagRealNeg => CellState.flagImagPos,
      CellState.flagImagPos => CellState.flagImagNeg,
      CellState.flagImagNeg => CellState.closed,
      CellState.opened => CellState.opened,
    };
    final oldFlag = state.flagType;
    final newFlag = next.flagType;
    if (oldFlag != null) {
      if (oldFlag.imaginary) {
        _flagImagCount--;
      } else {
        _flagRealCount--;
      }
    }
    if (newFlag != null) {
      if (newFlag.imaginary) {
        _flagImagCount++;
      } else {
        _flagRealCount++;
      }
    }
    _states[i] = next;
    _revision++;
    return true;
  }

  /// 直接设置某格的旗帜类型（存档恢复 / 测试用）。
  bool setFlag(int r, int c, MineType? type) {
    if (!inBounds(r, c)) return false;
    if (isOver) return false;
    final i = indexOf(r, c);
    if (_states[i] == CellState.opened) return false;
    _states[i] = type == null ? CellState.closed : CellState.flagOf(type);
    _recomputeDerived();
    _revision++;
    return true;
  }

  /// 按住 Chording 时用于凹陷预览的格子索引集合。
  ///
  /// 仅当该格为已翻开的数字格（含显示 0 的抵消格）时返回周围未插旗的未翻开格。
  Set<int> chordPreview(int r, int c) {
    if (!inBounds(r, c)) return const <int>{};
    if (isOver) return const <int>{};
    final i = indexOf(r, c);
    if (_states[i] != CellState.opened) return const <int>{};
    if (_neighborA[i] == 0 && _neighborB[i] == 0) return const <int>{};
    return <int>{
      for (final j in _neighbors(i))
        if (_states[j] == CellState.closed && !_states[j].hasFlag) j,
    };
  }

  /// 周围真实雷总数（实、虚分别计数，不抵消）。
  ({int real, int imag}) neighborMineTotals(int r, int c) {
    if (!inBounds(r, c)) return (real: 0, imag: 0);
    var real = 0;
    var imag = 0;
    for (final j in _neighbors(indexOf(r, c))) {
      final mine = _mines[j];
      if (mine == null) continue;
      if (mine.imaginary) {
        imag++;
      } else {
        real++;
      }
    }
    return (real: real, imag: imag);
  }

  /// 周围玩家旗帜数（实、虚分别计数）。
  ({int real, int imag}) neighborFlagTotals(int r, int c) {
    if (!inBounds(r, c)) return (real: 0, imag: 0);
    var real = 0;
    var imag = 0;
    for (final j in _neighbors(indexOf(r, c))) {
      final flag = _states[j].flagType;
      if (flag == null) continue;
      if (flag.imaginary) {
        imag++;
      } else {
        real++;
      }
    }
    return (real: real, imag: imag);
  }

  /// 该格是否满足 Chording 的旗帜条件（不实际展开）。
  bool canChord(int r, int c) {
    if (!inBounds(r, c) || isOver) return false;
    final i = indexOf(r, c);
    if (_states[i] != CellState.opened) return false;
    if (_neighborMineCount[i] == 0) return false;
    final tm = neighborMineTotals(r, c);
    final tf = neighborFlagTotals(r, c);
    if (mode == GameMode.circular) {
      return (tf.real == tm.real && tf.imag == tm.imag) ||
          (tf.real == tm.imag && tf.imag == tm.real);
    }
    return tf.real == tm.real && tf.imag == tm.imag;
  }

  /// 结局统计：正确标记、雷种标错、误插安全格、漏标真雷。
  int get correctFlagCount {
    if (!isOver) return 0;
    var count = 0;
    for (var i = 0; i < length; i++) {
      final mine = _mines[i];
      if (mine != null && _states[i].flagType == mine) count++;
    }
    return count;
  }

  int get wrongTypeFlagCount {
    if (!isOver) return 0;
    var count = 0;
    for (var i = 0; i < length; i++) {
      final mine = _mines[i];
      final flag = _states[i].flagType;
      if (mine != null && flag != null && flag != mine) count++;
    }
    return count;
  }

  int get wrongFlagCount {
    if (!isOver) return 0;
    var count = 0;
    for (var i = 0; i < length; i++) {
      if (_mines[i] == null && _states[i].hasFlag) count++;
    }
    return count;
  }

  int get missedMineCount {
    if (!isOver) return 0;
    var count = 0;
    for (var i = 0; i < length; i++) {
      if (_mines[i] != null && !_states[i].hasFlag) count++;
    }
    return count;
  }

  void _revealSafe(int start) {
    final stack = <int>[start];
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      if (_states[i] != CellState.closed) continue;
      if (_mines[i] != null) continue;
      _states[i] = CellState.opened;
      _openedCount++;
      if (_neighborMineCount[i] == 0) {
        for (final j in _neighbors(i)) {
          if (_states[j] == CellState.closed && _mines[j] == null) {
            stack.add(j);
          }
        }
      }
    }
  }

  void _afterChange() {
    final n = width * height;
    if (_status != GameStatus.lost &&
        _minesGenerated &&
        _openedCount == n - totalMines) {
      _status = GameStatus.won;
    }
    _revision++;
  }
}

/// 为测试与 UI 提供 (r, c) 计算。
extension BoardIndex on Board {
  int rowOf(int index) => index ~/ width;
  int colOf(int index) => index % width;
}
