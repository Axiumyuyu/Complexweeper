/// 核心数据模型，零 Flutter 依赖。
library;

import 'metric.dart';

/// 四种雷 / 旗帜类型。正负号表示代数符号，real/imag 表示实部或虚部（双曲模式下为 j 部）。
enum MineType {
  realPos(1, false),
  realNeg(-1, false),
  imagPos(1, true),
  imagNeg(-1, true);

  const MineType(this.sign, this.imaginary);

  /// +1 或 -1。
  final int sign;

  /// 实部为 false，虚部（i 或 j）为 true。
  final bool imaginary;

  /// 该类型在 [mode] 下的人类可读符号：+1 / -1 / +i / -i / +j / -j。
  String symbol(GameMode mode) {
    final unit = mode.imaginaryUnit;
    return '${sign > 0 ? '+' : '-'}${imaginary ? unit : '1'}';
  }

  /// 实雷还是虚雷。
  bool get isReal => !imaginary;

  /// 正号雷还是负号雷。
  bool get isPositive => sign > 0;
}

/// 单格的原生状态：未翻开、已翻开，或未翻开且插了某类旗。
enum CellState {
  closed,
  opened,
  flagRealPos,
  flagRealNeg,
  flagImagPos,
  flagImagNeg;

  /// 对应的旗帜类型；未插旗时返回 null。
  MineType? get flagType => switch (this) {
        CellState.closed || CellState.opened => null,
        CellState.flagRealPos => MineType.realPos,
        CellState.flagRealNeg => MineType.realNeg,
        CellState.flagImagPos => MineType.imagPos,
        CellState.flagImagNeg => MineType.imagNeg,
      };

  /// 由旗帜类型得到状态。
  static CellState flagOf(MineType type) => switch (type) {
        MineType.realPos => CellState.flagRealPos,
        MineType.realNeg => CellState.flagRealNeg,
        MineType.imagPos => CellState.flagImagPos,
        MineType.imagNeg => CellState.flagImagNeg,
      };

  bool get hasFlag => flagType != null;
}

/// 游戏模式。
enum GameMode {
  circular('circular', '圆复数', 'i'),
  minkowski('minkowski', '双曲', 'j');

  const GameMode(this.id, this.label, this.imaginaryUnit);

  /// 存档里的稳定字符串 id。
  final String id;

  /// UI 显示名称。
  final String label;

  /// 圆复数为 i，双曲为 j。
  final String imaginaryUnit;

  /// 对应的度规参数。
  MetricSigma get sigma =>
      this == GameMode.circular ? MetricSigma.circular : MetricSigma.minkowski;

  static GameMode fromId(String id) {
    for (final mode in values) {
      if (mode.id == id) return mode;
    }
    throw FormatException('unknown mode id: $id');
  }
}

/// 对局状态。
enum GameStatus {
  /// 尚未首点，雷未生成。
  ready,

  /// 进行中。
  playing,

  /// 胜利（所有非雷格已翻开）。
  won,

  /// 失败（踩中真雷）。
  lost,
}

/// 难度预设。
enum DifficultyPreset {
  beginner('初级', 9, 9, 10),
  intermediate('中级', 16, 16, 40),
  expert('高级', 30, 16, 99);

  const DifficultyPreset(this.label, this.width, this.height, this.totalMines);

  final String label;
  final int width;
  final int height;
  final int totalMines;

  GameConfig get config =>
      GameConfig(width: width, height: height, totalMines: totalMines);
}

/// 盘面尺寸与总雷数。自定义盘面参与校验。
class GameConfig {
  const GameConfig({
    required this.width,
    required this.height,
    required this.totalMines,
  });

  final int width;
  final int height;
  final int totalMines;

  static const int minSide = 4;
  static const int maxSide = 50;

  /// 首个 3x3 安全区至少需要 9 格可放，因此上限为 width*height - 9。
  int get maxMines => width * height - 9;

  bool get isValid => validate().isEmpty;

  /// 返回非空错误列表；空表示合法。
  List<String> validate() {
    final errors = <String>[];
    if (width < minSide || width > maxSide) {
      errors.add('宽度需在 $minSide ~ $maxSide 之间');
    }
    if (height < minSide || height > maxSide) {
      errors.add('高度需在 $minSide ~ $maxSide 之间');
    }
    if (totalMines < 1) {
      errors.add('雷数至少为 1');
    } else if (width * height - 9 >= 1 && totalMines > width * height - 9) {
      errors.add('雷数不能超过 ${width * height - 9}');
    }
    return errors;
  }

  GameConfig copyWith({int? width, int? height, int? totalMines}) => GameConfig(
        width: width ?? this.width,
        height: height ?? this.height,
        totalMines: totalMines ?? this.totalMines,
      );

  @override
  bool operator ==(Object other) =>
      other is GameConfig &&
      other.width == width &&
      other.height == height &&
      other.totalMines == totalMines;

  @override
  int get hashCode => Object.hash(width, height, totalMines);

  @override
  String toString() => 'GameConfig($width x $height, $totalMines mines)';
}

/// 一个格子的只读视图，供渲染与序列化使用。
class Cell {
  const Cell({
    required this.state,
    required this.mine,
    required this.neighborA,
    required this.neighborB,
    required this.neighborMineCount,
    required this.revealedBoom,
    required this.correctMine,
    required this.wrongMine,
    required this.wrongFlag,
    required this.missedMine,
  });

  final CellState state;

  /// 真实雷类型；未布雷或安全格为 null。
  final MineType? mine;

  /// 周围真实实雷净和（+1 记 +1，-1 记 -1；虚雷不计入）。
  final int neighborA;

  /// 周围真实虚雷净和（+i 记 +1，-i 记 -1）。
  final int neighborB;

  /// 周围 8 格真实雷总数（实、虚都算，正负都算，不抵消）。
  final int neighborMineCount;

  /// 是否是被玩家踩中的那颗雷（失败时红底引爆）。
  final bool revealedBoom;

  /// 结局标注：真雷且旗帜类型正确。
  final bool correctMine;

  /// 结局标注：真雷但旗帜类型错误。
  final bool wrongMine;

  /// 结局标注：安全格被误插旗。
  final bool wrongFlag;

  /// 结局标注：真雷未插旗（且不是引爆雷）。
  final bool missedMine;

  /// 该格在给定模式下的显示值（仅对已翻开且为空白/数字格有意义）。
  DisplayValue display(GameMode mode) =>
      Metric.display(mode.sigma, neighborA, neighborB);

  /// 是否是会自动泛洪的空白格（周围没有任何雷，不是代数上的 0）。
  bool get isBlank => neighborMineCount == 0;

  @override
  String toString() =>
      'Cell(state: $state, mine: $mine, a: $neighborA, b: $neighborB)';
}
