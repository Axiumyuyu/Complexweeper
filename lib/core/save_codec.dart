/// 存档 JSON 的序列化 / 反序列化。
///
/// schemaVersion = 1。所有字段都做严格校验，损坏数据统一抛 [SaveFormatException]。
library;

import 'dart:convert';

import 'board.dart';
import 'models.dart';

/// 当前存档格式版本。
const int kSaveSchemaVersion = 1;

/// 存档格式错误。
class SaveFormatException implements Exception {
  const SaveFormatException(this.message);

  final String message;

  @override
  String toString() => 'SaveFormatException: $message';
}

/// 解码后、尚未构造 [Board] 的存档数据。
class SaveData {
  const SaveData({
    required this.mode,
    required this.config,
    required this.minesGenerated,
    required this.elapsedSeconds,
    required this.status,
    required this.mines,
    required this.states,
  });

  final GameMode mode;
  final GameConfig config;
  final bool minesGenerated;
  final int elapsedSeconds;

  /// 只可能是 ready 或 playing。
  final GameStatus status;
  final List<MineType?> mines;
  final List<CellState> states;
}

/// 保存数据与棋盘互转。
class SaveCodec {
  const SaveCodec._();

  /// 把棋盘编码为 JSON 字符串。只允许未结束的对局。
  static String encode(Board board, int elapsedSeconds) {
    if (board.isOver) {
      throw SaveFormatException('cannot save a finished game');
    }
    if (elapsedSeconds < 0) {
      throw SaveFormatException('elapsedSeconds must be >= 0');
    }
    final cells = <List<Object?>>[];
    for (var i = 0; i < board.length; i++) {
      final mine = board.mines[i];
      final state = board.states[i];
      cells.add(<Object?>[
        mine?.index,
        switch (state) {
          CellState.closed => 0,
          CellState.opened => 1,
          CellState.flagRealPos => 2,
          CellState.flagRealNeg => 3,
          CellState.flagImagPos => 4,
          CellState.flagImagNeg => 5,
        },
      ]);
    }
    final map = <String, Object?>{
      'schemaVersion': kSaveSchemaVersion,
      'mode': board.mode.id,
      'width': board.width,
      'height': board.height,
      'totalMines': board.totalMines,
      'minesGenerated': board.minesGenerated,
      'elapsedSeconds': elapsedSeconds,
      'status': switch (board.status) {
        GameStatus.ready => 'ready',
        GameStatus.playing => 'playing',
        GameStatus.won => 'won',
        GameStatus.lost => 'lost',
      },
      'cells': cells,
    };
    return jsonEncode(map);
  }

  /// 解码 JSON 字符串；任何不符合格式的内容抛 [SaveFormatException]。
  static SaveData decode(String source) {
    Object? raw;
    try {
      raw = jsonDecode(source);
    } on FormatException catch (e) {
      throw SaveFormatException('invalid JSON: ${e.message}');
    }
    if (raw is! Map<String, Object?>) {
      throw const SaveFormatException('root must be an object');
    }
    final version = raw['schemaVersion'];
    if (version is! int || version != kSaveSchemaVersion) {
      throw SaveFormatException('unsupported schemaVersion: $version');
    }
    final modeRaw = raw['mode'];
    if (modeRaw is! String) {
      throw const SaveFormatException('mode must be a string');
    }
    final GameMode mode;
    try {
      mode = GameMode.fromId(modeRaw);
    } on FormatException catch (e) {
      throw SaveFormatException(e.message);
    }
    final width = _requireInt(raw, 'width');
    final height = _requireInt(raw, 'height');
    final totalMines = _requireInt(raw, 'totalMines');
    final elapsed = raw['elapsedSeconds'];
    if (elapsed is! int || elapsed < 0) {
      throw const SaveFormatException('elapsedSeconds must be a non-negative int');
    }
    final generated = raw['minesGenerated'];
    if (generated is! bool) {
      throw const SaveFormatException('minesGenerated must be bool');
    }
    final statusRaw = raw['status'];
    if (statusRaw is! String) {
      throw const SaveFormatException('status must be a string');
    }
    final GameStatus status = switch (statusRaw) {
      'ready' => GameStatus.ready,
      'playing' => GameStatus.playing,
      'won' || 'lost' =>
        throw const SaveFormatException('finished games must not be saved'),
      _ => throw SaveFormatException('unknown status: $statusRaw'),
    };
    final config = GameConfig(
      width: width,
      height: height,
      totalMines: totalMines,
    );
    final errors = config.validate();
    if (errors.isNotEmpty) {
      throw SaveFormatException('invalid config: ${errors.join('; ')}');
    }
    final cellsRaw = raw['cells'];
    final expected = width * height;
    if (cellsRaw is! List || cellsRaw.length != expected) {
      throw const SaveFormatException('cells length mismatch');
    }
    final mines = <MineType?>[];
    final states = <CellState>[];
    for (final entry in cellsRaw) {
      if (entry is! List || entry.length != 2) {
        throw const SaveFormatException('each cell must be [mine, state]');
      }
      final mineRaw = entry[0];
      final stateRaw = entry[1];
      MineType? mine;
      if (mineRaw != null) {
        if (mineRaw is! int || mineRaw < 0 || mineRaw >= MineType.values.length) {
          throw SaveFormatException('invalid mine type: $mineRaw');
        }
        mine = MineType.values[mineRaw];
      }
      if (stateRaw is! int || stateRaw < 0 || stateRaw > 5) {
        throw SaveFormatException('invalid cell state: $stateRaw');
      }
      final state = switch (stateRaw) {
        0 => CellState.closed,
        1 => CellState.opened,
        2 => CellState.flagRealPos,
        3 => CellState.flagRealNeg,
        4 => CellState.flagImagPos,
        5 => CellState.flagImagNeg,
        _ => throw SaveFormatException('invalid cell state: $stateRaw'),
      };
      if (state == CellState.opened && mine != null) {
        throw const SaveFormatException('an opened cell cannot contain a mine');
      }
      mines.add(mine);
      states.add(state);
    }
    final actualMines = mines.whereType<MineType>().length;
    if (generated) {
      if (actualMines != totalMines) {
        throw SaveFormatException(
          'mine count mismatch: $actualMines != $totalMines',
        );
      }
    } else if (actualMines != 0) {
      throw const SaveFormatException('mines present before generation');
    }
    if (status == GameStatus.ready && generated) {
      throw const SaveFormatException('ready game cannot have generated mines');
    }
    return SaveData(
      mode: mode,
      config: config,
      minesGenerated: generated,
      elapsedSeconds: elapsed,
      status: status,
      mines: mines,
      states: states,
    );
  }

  /// 解码并构造棋盘；格式错误抛 [SaveFormatException]。
  static Board decodeBoard(String source) {
    final data = decode(source);
    try {
      return Board.restore(
        mode: data.mode,
        config: data.config,
        minesGenerated: data.minesGenerated,
        mines: data.mines,
        states: data.states,
        status: data.status,
      );
    } on ArgumentError catch (e) {
      throw SaveFormatException('$e');
    }
  }

  static int _requireInt(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value is! int) {
      throw SaveFormatException('$key must be an int');
    }
    return value;
  }
}
