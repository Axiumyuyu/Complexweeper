/// 主界面：顶部 LED 状态栏、可缩放棋盘视口、底部工具栏与菜单。
library;

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../app/game_controller.dart';
import '../core/board.dart';
import '../core/models.dart';
import 'atlas_loader.dart';
import 'board_painter.dart';
import 'dialogs.dart';
import 'led_bar.dart';
import 'mobile_toolbar.dart';

/// 复扫雷主界面。
///
/// 桌面端：左键翻开、右键循环旗帜、中键或左右键同时按下 Chording。
/// 移动端：单指点击按当前工具操作，已翻开数字格直接 Chording；
/// 双指捏合/平移由 [InteractiveViewer] 处理。
class GamePage extends StatefulWidget {
  const GamePage({
    super.key,
    required this.controller,
    required this.atlas,
    this.cellSize = 16,
  });

  final GameController controller;
  final AtlasBundle atlas;
  final double cellSize;

  @override
  State<GamePage> createState() => _GamePageState();
}

/// 一次按下周期的指针信息。
class _PointerRecord {
  _PointerRecord(this.pointer, this.kind, this.buttons, this.index, this.local);

  final int pointer;
  final PointerDeviceKind kind;

  /// 当前仍然按下的按钮位掩码。
  int buttons;
  final int index;
  final Offset local;
  bool moved = false;
}

class _GamePageState extends State<GamePage> {
  /// 视口变换（平移 + 缩放）。初始为单位矩阵：棋盘尺寸不小于视口并由 Center 居中。
  final TransformationController _tc = TransformationController();

  final GlobalKey _boardKey = GlobalKey();

  /// 当前按下的指针。
  final Map<int, _PointerRecord> _pointers = <int, _PointerRecord>{};

  /// 当前累积的按钮位掩码（所有指针的并集）。
  int _buttonsDown = 0;

  /// 当前 Chording 预览的目标格索引与预览集合。
  int? _chordIndex;
  Set<int> _preview = const <int>{};

  /// 当前按下的格子索引（用于笑脸 scan）。
  int? _pressedIndex;

  /// 当前按压周期内是否出现过双键（左+右）。
  bool _multiButton = false;

  /// 当前按压周期是否已经触发过 Chording。
  bool _chordFired = false;

  /// 本次按压是否因拖动/Chording 而需要抑制单键动作。
  bool _suppressClick = false;

  /// 视图是否已固定（禁止拖动与缩放）。
  bool _pinned = false;

  GameController get _c => widget.controller;
  AtlasBundle get _atlas => widget.atlas;
  double get _cellSize => widget.cellSize;

  @override
  void initState() {
    super.initState();
    _lastBoard = _c.board;
    _c.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant GamePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _clearGestureState();
      _tc.value = Matrix4.identity();
    }
  }

  @override
  void dispose() {
    _c.removeListener(_onControllerChanged);
    _tc.dispose();
    super.dispose();
  }

  void _clearGestureState() {
    _pointers.clear();
    _buttonsDown = 0;
    _chordIndex = null;
    _preview = const <int>{};
    _pressedIndex = null;
    _multiButton = false;
    _chordFired = false;
    _suppressClick = false;
  }

  void _onControllerChanged() {
    // 新局/读档后棋盘尺寸可能变化：清理过期手势状态，并把视图复位到居中。
    final board = _c.board;
    var resetView = false;
    if (_chordIndex != null && _chordIndex! >= board.length) {
      _chordIndex = null;
      _preview = const <int>{};
    }
    if (_pressedIndex != null && _pressedIndex! >= board.length) {
      _pressedIndex = null;
    }
    final stale = _pointers.values.any((p) => p.index >= board.length);
    if (stale) {
      _clearGestureState();
      resetView = true;
    }
    if (_lastBoard != board) {
      _lastBoard = board;
      resetView = true;
    }
    if (resetView) _tc.value = Matrix4.identity();
    if (mounted) setState(() {});
  }

  Board? _lastBoard;

  // ---- 坐标 ----

  RenderBox? _boardRenderBox() {
    final object = _boardKey.currentContext?.findRenderObject();
    return object is RenderBox && object.hasSize ? object : null;
  }

  /// 把棋盘 widget 的本地坐标换算为格坐标；越界返回 null。
  ({int r, int c})? _cellAt(Offset local) {
    final r = (local.dy / _cellSize).floor();
    final c = (local.dx / _cellSize).floor();
    if (r < 0 || c < 0 || r >= _c.board.height || c >= _c.board.width) {
      return null;
    }
    return (r: r, c: c);
  }

  bool _isOpenedNumber(int index) {
    final board = _c.board;
    if (index < 0 || index >= board.length) return false;
    final cell = board.cellAtIndex(index);
    return cell.state == CellState.opened && !cell.isBlank;
  }

  bool _hasBothKeys(int buttons) =>
      (buttons & (kPrimaryButton | kSecondaryButton)) ==
      (kPrimaryButton | kSecondaryButton);

  // ---- 桌面指针处理 ----

  void _onPointerDown(PointerDownEvent e) {
    if (e.kind == PointerDeviceKind.touch) return;
    if (e.buttons == 0) return;
    final box = _boardRenderBox();
    if (box == null) return;
    final local = box.globalToLocal(e.position);
    final cell = _cellAt(local);
    final index = cell == null ? -1 : _c.board.indexOf(cell.r, cell.c);
    final firstPointer = _pointers.isEmpty;
    _pointers[e.pointer] = _PointerRecord(
      e.pointer,
      e.kind,
      e.buttons,
      index,
      e.position,
    );
    _buttonsDown |= e.buttons;
    if (firstPointer) {
      // 新的按压周期。
      _suppressClick = false;
      _chordFired = false;
      _multiButton = false;
      _pressedIndex = null;
    }
    if (_hasBothKeys(_buttonsDown)) _multiButton = true;
    if (index >= 0) _pressedIndex = index;
    final hasMiddle = (_buttonsDown & kMiddleMouseButton) != 0;
    if ((hasMiddle || _hasBothKeys(_buttonsDown)) &&
        index >= 0 &&
        _chordIndex == null &&
        _isOpenedNumber(index)) {
      _beginChord(index);
    }
    _refresh();
  }

  void _onPointerMove(PointerMoveEvent e) {
    final record = _pointers[e.pointer];
    if (record == null) return;
    if (e.buttons != record.buttons) {
      record.buttons = e.buttons;
      var mask = 0;
      for (final p in _pointers.values) {
        mask |= p.buttons;
      }
      _buttonsDown = mask;
      if (_hasBothKeys(mask)) _multiButton = true;
      final hasMiddle = (mask & kMiddleMouseButton) != 0;
      if ((hasMiddle || _hasBothKeys(mask)) &&
          record.index >= 0 &&
          _chordIndex == null &&
          _isOpenedNumber(record.index)) {
        _beginChord(record.index);
      }
    }
    final delta = e.position - record.local;
    if (!record.moved && delta.distance > kTouchSlop) {
      record.moved = true;
      _suppressClick = true;
      _clearPreview();
      _pressedIndex = null;
      _refresh();
    }
  }

  void _onPointerUp(PointerUpEvent e) {
    final record = _pointers.remove(e.pointer);
    if (record == null) return;
    _buttonsDown = _remainingButtons();
    _handleRelease(record, _buttonsDown, cancelled: false);
  }

  void _onPointerCancel(PointerCancelEvent e) {
    final record = _pointers.remove(e.pointer);
    if (record == null) return;
    _buttonsDown = _remainingButtons();
    _handleRelease(record, _buttonsDown, cancelled: true);
  }

  int _remainingButtons() {
    var mask = 0;
    for (final p in _pointers.values) {
      mask |= p.buttons;
    }
    return mask;
  }

  void _handleRelease(
    _PointerRecord record,
    int remainingButtons, {
    required bool cancelled,
  }) {
    if (_chordIndex != null) {
      final chording = _chordIndex!;
      if (remainingButtons == 0) {
        final suppress = _suppressClick;
        _clearPreview();
        _pressedIndex = null;
        // 按压期间移动过（拖拽）则取消判定。
        if (!cancelled && !suppress) {
          _c.chordAt(_c.board.rowOf(chording), _c.board.colOf(chording));
        }
        _suppressClick = false;
        _chordFired = false;
        _multiButton = false;
      }
      _refresh();
      return;
    }

    _pressedIndex = null;
    if (remainingButtons != 0) {
      // 仍有按键按住，等待全部松开再判定。
      _refresh();
      return;
    }

    final suppress = _suppressClick || _chordFired || _multiButton || cancelled;
    _suppressClick = false;
    _chordFired = false;
    _multiButton = false;
    _refresh();
    if (suppress) return;
    if (record.index < 0 || record.moved) return;
    final r = _c.board.rowOf(record.index);
    final c = _c.board.colOf(record.index);
    if (record.buttons & kSecondaryButton != 0) {
      _c.cycleFlagAt(r, c);
    } else if (record.buttons & kPrimaryButton != 0) {
      // 桌面端左键也遵循底部选中的工具，与移动端点击语义一致；
      // 选「翻格」时保持原有的直接翻开行为。
      if (_c.tool == Tool.open) {
        _c.openCell(r, c);
      } else {
        _c.tapCell(r, c);
      }
    }
  }

  void _beginChord(int index) {
    _chordIndex = index;
    _chordFired = true;
    _suppressClick = false;
    _preview = _c.chordPreview(_c.board.rowOf(index), _c.board.colOf(index));
    _refresh();
  }

  void _clearPreview() {
    _chordIndex = null;
    _preview = const <int>{};
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  // ---- 触摸 ----

  void _onTouchTapUp(TapUpDetails details) {
    if (details.kind != PointerDeviceKind.touch) return;
    final box = _boardRenderBox();
    if (box == null) return;
    final cell = _cellAt(box.globalToLocal(details.globalPosition));
    if (cell == null) return;
    _c.tapCell(cell.r, cell.c);
  }

  void _resetView() {
    _tc.value = Matrix4.identity();
  }

  void _togglePinned() {
    setState(() => _pinned = !_pinned);
  }

  String _faceFor(GameController c) {
    if (c.status == GameStatus.won) return 'win';
    if (c.status == GameStatus.lost) return 'dead';
    if (_chordIndex != null) return 'scan';
    if (_pressedIndex != null) {
      final cell = c.board.cellAtIndex(_pressedIndex!);
      if (cell.state == CellState.closed) return 'scan';
      if (cell.state == CellState.opened && !cell.isBlank) return 'scan';
    }
    return 'normal';
  }

  Future<void> _onFaceTap() async {
    if (!_c.hasUnsavedProgress) {
      _c.newGame();
      _resetView();
      return;
    }
    final ok = await showConfirmDialog(
      context,
      title: '重新开始？',
      message: '当前进度将被清空。',
    );
    if (!ok || !mounted) return;
    _c.newGame();
    _resetView();
  }

  Future<bool> _confirmLoseProgress() async {
    if (!_c.hasUnsavedProgress) return true;
    final ok = await showConfirmDialog(
      context,
      title: '放弃当前进度？',
      message: '切换后将开始新的一局，当前进度将被清空。',
    );
    return ok;
  }

  Future<void> _changeMode(GameMode mode) async {
    if (mode == _c.mode) return;
    if (!await _confirmLoseProgress() || !mounted) return;
    _c.switchMode(mode);
    _resetView();
  }

  Future<void> _changeDifficulty(DifficultyPreset preset) async {
    if (preset.config == _c.config) return;
    if (!await _confirmLoseProgress() || !mounted) return;
    _c.newGame(preset: preset);
    _resetView();
  }

  Future<void> _newCustomConfig() async {
    final config = await showCustomConfigDialog(context, initial: _c.config);
    if (config == null || !mounted) return;
    if (!await _confirmLoseProgress() || !mounted) return;
    _c.startNewWithConfig(config);
    _resetView();
  }

  void _toggleTheme() {
    _c.setTheme(_c.theme == AppTheme.color ? AppTheme.mono : AppTheme.color);
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final monochrome = c.theme == AppTheme.mono;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('复扫雷'),
        titleSpacing: 8,
        actions: [
          PopupMenuButton<GameMode>(
            key: const Key('menu-mode'),
            tooltip: '模式',
            onSelected: _changeMode,
            itemBuilder: (context) => [
              for (final mode in GameMode.values)
                PopupMenuItem<GameMode>(
                  key: Key('mode-${mode.id}'),
                  value: mode,
                  child: Row(
                    children: [
                      Icon(
                        mode == c.mode ? Icons.radio_button_checked : Icons.radio_button_off,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(mode.label),
                    ],
                  ),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(c.mode.label),
                  const Icon(Icons.arrow_drop_down, size: 18),
                ],
              ),
            ),
          ),
          PopupMenuButton<Object>(
            key: const Key('menu-difficulty'),
            tooltip: '难度',
            onSelected: (value) {
              if (value is DifficultyPreset) {
                _changeDifficulty(value);
              } else {
                _newCustomConfig();
              }
            },
            itemBuilder: (context) => [
              for (final preset in DifficultyPreset.values)
                PopupMenuItem<Object>(
                  key: Key('preset-${preset.name}'),
                  value: preset,
                  child: Row(
                    children: [
                      Icon(
                        c.activePreset == preset
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${preset.label} ${preset.width}×${preset.height} · ${preset.totalMines}雷',
                      ),
                    ],
                  ),
                ),
              const PopupMenuDivider(),
              const PopupMenuItem<Object>(
                key: Key('preset-custom'),
                value: 'custom',
                child: Row(
                  children: [
                    Icon(Icons.tune, size: 18),
                    SizedBox(width: 8),
                    Text('自定义…'),
                  ],
                ),
              ),
            ],
            icon: const Icon(Icons.flag),
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
          ),
          IconButton(
            key: const Key('menu-theme'),
            tooltip: monochrome ? '切换彩色主题' : '切换黑白高对比主题',
            icon: Icon(monochrome ? Icons.contrast : Icons.palette),
            onPressed: _toggleTheme,
          ),
          IconButton(
            key: const Key('reset-view'),
            tooltip: '重置视图',
            icon: const Icon(Icons.center_focus_strong),
            onPressed: _resetView,
          ),
          IconButton(
            key: const Key('pin-view'),
            tooltip: _pinned ? '取消固定' : '固定界面',
            isSelected: _pinned,
            icon: const Icon(Icons.push_pin_outlined),
            selectedIcon: const Icon(Icons.push_pin),
            visualDensity: VisualDensity.compact,
            onPressed: _togglePinned,
          ),
          IconButton(
            key: const Key('menu-help'),
            tooltip: '玩法说明',
            icon: const Icon(Icons.help_outline),
            visualDensity: VisualDensity.compact,
            onPressed: () => showRulesDialog(context, mode: c.mode),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: LedBar(
                realText: c.realLedText,
                imagText: c.imagLedText,
                timeText: c.timerText,
                face: _faceFor(c),
                atlas: _atlas,
                monochrome: monochrome,
                onFaceTap: _onFaceTap,
              ),
            ),
            Expanded(
              child: ColoredBox(
                color: scheme.surfaceContainerLowest,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final viewport = constraints.biggest;
                    final boardSize = Size(
                      c.board.width * _cellSize,
                      c.board.height * _cellSize,
                    );
                    return Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: _onPointerDown,
                      onPointerMove: _onPointerMove,
                      onPointerUp: _onPointerUp,
                      onPointerCancel: _onPointerCancel,
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTapUp: _onTouchTapUp,
                        child: InteractiveViewer(
                          transformationController: _tc,
                          constrained: false,
                          boundaryMargin: const EdgeInsets.all(double.infinity),
                          minScale: 0.5,
                          maxScale: 4,
                          clipBehavior: Clip.hardEdge,
                          panEnabled: !_pinned,
                          scaleEnabled: !_pinned,
                          child: SizedBox(
                            width: math.max(boardSize.width, viewport.width),
                            height: math.max(boardSize.height, viewport.height),
                            child: Center(
                              child: SizedBox(
                                key: _boardKey,
                                width: boardSize.width,
                                height: boardSize.height,
                                child: BoardView(
                                  key: const Key('board'),
                                  board: c.board,
                                  atlas: _atlas,
                                  monochrome: monochrome,
                                  cellSize: _cellSize,
                                  preview: _preview,
                                  boardRevision: c.board.revision,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            MobileToolbar(
              mode: c.mode,
              selected: c.tool,
              onSelected: c.setTool,
            ),
          ],
        ),
      ),
    );
  }
}
