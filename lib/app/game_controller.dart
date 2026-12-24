/// 游戏状态控制器：把 [Board]、存档、计时器与 UI 交互串在一起。
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';

import '../core/board.dart';
import '../core/models.dart';
import '../core/save_codec.dart';
import 'storage.dart';

/// 视觉主题：彩色经典 / 黑白高对比。
enum AppTheme { color, mono }

/// 移动端底部工具栏的当前工具。
enum Tool { open, realPos, realNeg, imagPos, imagNeg }

extension ToolX on Tool {
  MineType? get mineType => switch (this) {
        Tool.open => null,
        Tool.realPos => MineType.realPos,
        Tool.realNeg => MineType.realNeg,
        Tool.imagPos => MineType.imagPos,
        Tool.imagNeg => MineType.imagNeg,
      };

  /// 该工具在给定模式下的显示符号。
  String label(GameMode mode) => switch (this) {
        Tool.open => '翻格',
        Tool.realPos => '+1',
        Tool.realNeg => '-1',
        Tool.imagPos => '+${mode.imaginaryUnit}',
        Tool.imagNeg => '-${mode.imaginaryUnit}',
      };
}

/// 应用状态与业务操作。
class GameController extends ChangeNotifier {
  GameController({
    required this.storage,
    Random? random,
    this.enableTimer = true,
    this.autosaveDelay = const Duration(milliseconds: 300),
    GameMode mode = GameMode.circular,
    GameConfig config = const GameConfig(width: 9, height: 9, totalMines: 10),
    DifficultyPreset? initialPreset = DifficultyPreset.beginner,
    Board? board,
  })  : _random = random,
        _mode = board?.mode ?? mode,
        _config = board?.config ?? config,
        activePreset =
            board != null ? _presetForConfig(board.config) : initialPreset,
        _board = board ?? Board.newBoard(config, mode, random: random) {
    _restoreFuture = _restore();
  }

  /// 查找与给定配置匹配的预设难度（无匹配返回 null）。
  static DifficultyPreset? _presetForConfig(GameConfig config) {
    for (final preset in DifficultyPreset.values) {
      if (preset.config == config) return preset;
    }
    return null;
  }

  final SaveStorage storage;
  final Random? _random;
  final bool enableTimer;

  /// 棋盘变化后延迟落盘的时间。
  final Duration autosaveDelay;

  GameMode _mode;
  GameConfig _config;
  Board _board;
  int _elapsedSeconds = 0;
  AppTheme _theme = AppTheme.color;
  Tool _tool = Tool.open;

  /// 当前选中的预设难度；自定义关卡时为 null。
  DifficultyPreset? activePreset;

  bool _initialized = false;
  bool _timerPaused = false;
  bool _timerRunning = false;
  Timer? _secondTimer;
  Timer? _saveTimer;
  bool _saveScheduled = false;
  bool _disposed = false;
  Future<void>? _restoreFuture;

  /// 持久化写入串行化，避免并发写乱序。
  Future<void> _writeChain = Future<void>.value();

  /// 初始化（读取存档）完成的 Future。
  Future<void> get initialized => _restoreFuture ?? Future<void>.value();

  GameMode get mode => _mode;
  GameConfig get config => _config;
  Board get board => _board;
  int get elapsedSeconds => _elapsedSeconds;
  AppTheme get theme => _theme;
  Tool get tool => _tool;
  bool get initializedDone => _initialized;
  bool get timerPaused => _timerPaused;

  /// 是否存在进行中/已插旗的未完成进度（切换模式或难度前需要确认）。
  bool get hasUnsavedProgress {
    if (_board.isOver) return false;
    if (_board.status == GameStatus.playing) return true;
    return _board.states.any((state) => state.hasFlag);
  }

  GameStatus get status => _board.status;

  /// 主界面 LED 文本：首点前显示占位横杠。
  String get realLedText {
    final value = _board.remainingReal;
    return value == null ? '--' : '$value';
  }

  String get imagLedText {
    final value = _board.remainingImag;
    final unit = _mode.imaginaryUnit;
    return value == null ? '--$unit' : '$value$unit';
  }

  /// 计时器文本，至少 4 位。
  String get timerText {
    final text = '$_elapsedSeconds';
    return text.length >= 4 ? text : text.padLeft(4, '0');
  }

  /// 初始化：读取并恢复存档。损坏的数据会被静默丢弃，回到默认开局。
  Future<void> _restore() async {
    final source = await storage.read();
    if (source != null) {
      try {
        final data = SaveCodec.decode(source);
        final restored = Board.restore(
          mode: data.mode,
          config: data.config,
          minesGenerated: data.minesGenerated,
          mines: data.mines,
          states: data.states,
          status: data.status,
          random: _random,
        );
        _board = restored;
        _mode = data.mode;
        _config = data.config;
        _elapsedSeconds = data.elapsedSeconds;
        activePreset = _presetForConfig(data.config);
        // 恢复后停表，直到下一次有效操作才继续计时。
        _timerPaused = data.status == GameStatus.playing;
      } on Object {
        await storage.clear();
      }
    }
    _initialized = true;
    if (!_disposed) {
      _syncTimer();
      notifyListeners();
    }
  }

  void setTheme(AppTheme theme) {
    if (_theme == theme) return;
    _theme = theme;
    notifyListeners();
  }

  void setTool(Tool tool) {
    if (_tool == tool) return;
    _tool = tool;
    notifyListeners();
  }

  /// 开始全新一局：清空旧存档并重置计时。
  void newGame({
    GameMode? mode,
    GameConfig? config,
    DifficultyPreset? preset,
  }) {
    if (mode != null) _mode = mode;
    if (preset != null) {
      activePreset = preset;
      _config = preset.config;
    } else if (config != null) {
      _config = config;
      activePreset = _presetForConfig(config);
    }
    _resetBoard();
    _clearSaveNow();
    notifyListeners();
  }

  /// 用当前模式和新配置重开（切换难度或自定义关卡）。
  void startNewWithConfig(GameConfig config, {DifficultyPreset? preset}) {
    _config = config;
    activePreset = preset ?? _presetForConfig(config);
    _resetBoard();
    _clearSaveNow();
    notifyListeners();
  }

  /// 切换模式并用当前配置重开。
  void switchMode(GameMode mode) {
    if (_mode == mode) return;
    _mode = mode;
    _resetBoard();
    _clearSaveNow();
    notifyListeners();
  }

  void _resetBoard() {
    _board = Board.newBoard(_config, _mode, random: _random);
    _elapsedSeconds = 0;
    _timerPaused = false;
    _secondTimer?.cancel();
    _secondTimer = null;
    _timerRunning = false;
    _cancelSaveTimer();
    _tool = Tool.open;
  }

  /// 手动推进计时（测试用；正常由内部 Timer 每秒调用）。
  void tick({int seconds = 1}) {
    if (!_initialized || _disposed) return;
    if (_board.status != GameStatus.playing || _timerPaused) return;
    _elapsedSeconds += seconds;
    if (_saveScheduled) _scheduleSave();
    notifyListeners();
  }

  void _syncTimer() {
    final shouldRun = enableTimer &&
        _initialized &&
        !_disposed &&
        _board.status == GameStatus.playing &&
        !_timerPaused;
    if (shouldRun) {
      if (_timerRunning) return;
      _timerRunning = true;
      _secondTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_disposed) return;
        if (_board.status != GameStatus.playing || _timerPaused) {
          _syncTimer();
          return;
        }
        _elapsedSeconds++;
        // 计时推进期间定期同步存档，避免强杀丢失过久计时。
        if (_elapsedSeconds % 5 == 0) _scheduleSave();
        notifyListeners();
      });
    } else {
      _timerRunning = false;
      _secondTimer?.cancel();
      _secondTimer = null;
    }
  }

  void _resumeTimerIfNeeded() {
    if (_timerPaused) {
      _timerPaused = false;
      _syncTimer();
    }
  }

  /// 操作有效后统一处理：计时、胜负、存档与通知。
  void _afterAction(bool changed) {
    if (!changed) return;
    _resumeTimerIfNeeded();
    if (_board.isOver) {
      _secondTimer?.cancel();
      _secondTimer = null;
      _timerRunning = false;
      _cancelSaveTimer();
      _clearSaveNow();
    } else {
      _syncTimer();
      _scheduleSave();
    }
    notifyListeners();
  }

  /// 桌面左键：翻开未插旗的未翻开格。返回是否产生变化。
  bool openCell(int r, int c) {
    if (!_initialized || _disposed) return false;
    final changed = _board.primaryOpen(r, c);
    _afterAction(changed);
    return changed;
  }

  /// 桌面右键：循环五种未翻开状态。
  bool cycleFlagAt(int r, int c) {
    if (!_initialized || _disposed) return false;
    final changed = _board.cycleFlag(r, c);
    _afterAction(changed);
    return changed;
  }

  /// 对已翻开数字格执行 Chording。返回是否产生变化。
  bool chordAt(int r, int c) {
    if (!_initialized || _disposed) return false;
    final changed = _board.chord(r, c);
    _afterAction(changed);
    return changed;
  }

  /// 移动端单指点击：按当前工具处理。
  ///
  /// 已翻开的数字格（含 0，不含空白）无论工具都触发 Chording。
  bool tapCell(int r, int c) {
    if (!_initialized || _disposed) return false;
    if (!_board.inBounds(r, c)) return false;
    final index = _board.indexOf(r, c);
    final state = _board.states[index];
    if (state == CellState.opened) {
      return chordAt(r, c);
    }
    if (_tool == Tool.open) {
      return openCell(r, c);
    }
    // 旗工具：无旗或异旗 → 设为该旗；同旗 → 取消。
    final wanted = _tool.mineType!;
    if (state.flagType == wanted) {
      return _setFlag(r, c, null);
    }
    return _setFlag(r, c, wanted);
  }

  bool _setFlag(int r, int c, MineType? type) {
    final changed = _board.setFlag(r, c, type);
    _afterAction(changed);
    return changed;
  }

  /// 桌面 Chording 按住期间可翻格子的预览集合。
  Set<int> chordPreview(int r, int c) => _board.chordPreview(r, c);

  /// 该格是否满足 Chording 展开条件（不实际展开）。
  bool canChordAt(int r, int c) => _board.canChord(r, c);

  // ---- 存档 ----

  void _scheduleSave() {
    if (_disposed || _board.isOver) return;
    _saveScheduled = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(autosaveDelay, () {
      _saveTimer = null;
      _flushSave();
    });
  }

  void _cancelSaveTimer() {
    _saveTimer?.cancel();
    _saveTimer = null;
  }

  /// 立即落盘（生命周期切后台、退出时调用）。
  Future<void> flushSave() async {
    _cancelSaveTimer();
    await _flushSave();
  }

  Future<void> _flushSave() {
    if (_disposed || _board.isOver || !_initialized) {
      return Future<void>.value();
    }
    final String encoded;
    try {
      encoded = SaveCodec.encode(_board, _elapsedSeconds);
    } on SaveFormatException {
      return Future<void>.value();
    }
    _saveScheduled = false;
    _writeChain = _writeChain.then((_) async {
      await storage.write(encoded);
    });
    return _writeChain;
  }

  void _clearSaveNow() {
    _cancelSaveTimer();
    _saveScheduled = false;
    _writeChain = _writeChain.then((_) async {
      await storage.clear();
    });
  }

  /// 生命周期回调：切后台/隐藏/退出时强制落盘。
  void handleLifecycleChange(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        flushSave();
      case AppLifecycleState.resumed:
        break;
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    // 退出前把当前进度写出去。
    if (_initialized && !_board.isOver) {
      try {
        final encoded = SaveCodec.encode(_board, _elapsedSeconds);
        _writeChain = _writeChain.then((_) => storage.write(encoded));
      } on Object {
        // 忽略。
      }
    }
    _disposed = true;
    _secondTimer?.cancel();
    _secondTimer = null;
    _cancelSaveTimer();
    super.dispose();
  }
}
