/// 二次度规抽象：σ = +1 圆复数（i² = -1），σ = -1 双曲复数（j² = +1）。
///
/// 显示值全部来自整数表，任何计算都不使用浮点开方。
library;

/// 一个已经化简的显示值：coefficient * sqrt(radicand)，imaginary 为真时再乘虚数单位。
class DisplayValue {
  const DisplayValue({
    required this.coefficient,
    required this.radicand,
    required this.imaginary,
  });

  /// 根号外的整数系数（0、1、2、…）。
  final int coefficient;

  /// 根号内的无平方因子整数（0 或 1 时无根号）。
  final int radicand;

  /// 是否带虚数单位（双曲模式 Q < 0 时为 true）。
  final bool imaginary;

  /// 值是否为零（如纯抵消对）。
  bool get isZero => coefficient == 0;

  /// 是否以整数直接显示（不含根号）。
  bool get isInteger => radicand == 1;

  /// 规范键：用于图标槽位、去重与测试比对，例如 "0"、"2√2"、"√3i"、"8i"。
  String get key {
    if (coefficient == 0) return '0';
    if (radicand == 1) {
      if (imaginary) return coefficient == 1 ? 'i' : '${coefficient}i';
      return '$coefficient';
    }
    final buffer = StringBuffer();
    if (coefficient != 1) buffer.write(coefficient);
    buffer.write('√$radicand');
    if (imaginary) buffer.write('i');
    return buffer.toString();
  }

  /// 纯文本表示（不含根号字符时用 ^0.5 记号，仍保持确定性）。
  String get plainText => key.replaceAll('√', '√');

  @override
  String toString() => key;

  @override
  bool operator ==(Object other) =>
      other is DisplayValue &&
      other.coefficient == coefficient &&
      other.radicand == radicand &&
      other.imaginary == imaginary;

  @override
  int get hashCode => Object.hash(coefficient, radicand, imaginary);
}

/// 度规参数。0 预留给将来可能扩展的对偶数（ε² = 0）。
enum MetricSigma {
  circular(1),
  minkowski(-1),
  dual(0);

  const MetricSigma(this.value);

  /// σ 的整数值。
  final int value;

  /// 名称。
  String get label => switch (this) {
        MetricSigma.circular => 'circular',
        MetricSigma.minkowski => 'minkowski',
        MetricSigma.dual => 'dual',
      };
}

/// 把 (a, b) 映射到显示值，全部基于整数查表。
class Metric {
  const Metric._();

  /// 计算 Q = a² + σ b²。
  static int q(MetricSigma sigma, int a, int b) =>
      a * a + sigma.value * b * b;

  /// 判断组合是否在规格允许的范围内（|a| + |b| <= 8）。
  static bool isRepresentable(int a, int b) => a.abs() + b.abs() <= 8;

  /// 是否会自动泛洪的空白格（真实雷总数为 0，不是代数 Q == 0）。
  static bool isBlank(int a, int b) => a == 0 && b == 0;

  /// 返回 (a, b) 在给定度规下的显示值。超出范围时抛 [ArgumentError]。
  static DisplayValue display(MetricSigma sigma, int a, int b) {
    if (!isRepresentable(a, b)) {
      throw ArgumentError('|a| + |b| must be <= 8, got a=$a, b=$b');
    }
    final value = q(sigma, a, b);
    switch (sigma) {
      case MetricSigma.circular:
        // 圆复数下 Q = a² + b² 非负，且只能是平方和。
        if (value < 0) {
          throw ArgumentError('circular metric produced negative Q: $value');
        }
        return _sqrtTable[value] ??
            (throw ArgumentError('unexpected circular Q=$value'));
      case MetricSigma.minkowski:
        if (value < 0) {
          final base = _sqrtTable[-value];
          if (base == null) {
            throw ArgumentError('unexpected minkowski Q=$value');
          }
          return DisplayValue(
            coefficient: base.coefficient,
            radicand: base.radicand,
            imaginary: true,
          );
        }
        return _sqrtTable[value] ??
            (throw ArgumentError('unexpected minkowski Q=$value'));
      case MetricSigma.dual:
        // 对偶数度规：Q = a²，b 不参与。仅在扩展时启用。
        return _sqrtTable[value] ??
            (throw ArgumentError('unexpected dual Q=$value'));
    }
  }

  /// 51 种并集显示值：圆 24 种 + 双曲实 20 种 + 双曲虚 19 种，按 key 去重。
  static Set<DisplayValue> allDisplays() {
    final set = <DisplayValue>{};
    for (var a = -8; a <= 8; a++) {
      for (var b = -8; b <= 8; b++) {
        if (!isRepresentable(a, b)) continue;
        set.add(display(MetricSigma.circular, a, b));
        set.add(display(MetricSigma.minkowski, a, b));
      }
    }
    return set;
  }

  /// 圆复数模式的 24 种显示值。
  static Set<DisplayValue> circularDisplays() {
    final set = <DisplayValue>{};
    for (var a = -8; a <= 8; a++) {
      for (var b = -8; b <= 8; b++) {
        if (!isRepresentable(a, b)) continue;
        set.add(display(MetricSigma.circular, a, b));
      }
    }
    return set;
  }

  /// 双曲模式的 39 种显示值。
  static Set<DisplayValue> minkowskiDisplays() {
    final set = <DisplayValue>{};
    for (var a = -8; a <= 8; a++) {
      for (var b = -8; b <= 8; b++) {
        if (!isRepresentable(a, b)) continue;
        set.add(display(MetricSigma.minkowski, a, b));
      }
    }
    return set;
  }

  /// Q ∈ [0, 64] 的整数平方根化简表。
  static const Map<int, DisplayValue> _sqrtTable = {
    0: DisplayValue(coefficient: 0, radicand: 0, imaginary: false),
    1: DisplayValue(coefficient: 1, radicand: 1, imaginary: false),
    2: DisplayValue(coefficient: 1, radicand: 2, imaginary: false),
    3: DisplayValue(coefficient: 1, radicand: 3, imaginary: false),
    4: DisplayValue(coefficient: 2, radicand: 1, imaginary: false),
    5: DisplayValue(coefficient: 1, radicand: 5, imaginary: false),
    6: DisplayValue(coefficient: 1, radicand: 6, imaginary: false),
    7: DisplayValue(coefficient: 1, radicand: 7, imaginary: false),
    8: DisplayValue(coefficient: 2, radicand: 2, imaginary: false),
    9: DisplayValue(coefficient: 3, radicand: 1, imaginary: false),
    10: DisplayValue(coefficient: 1, radicand: 10, imaginary: false),
    11: DisplayValue(coefficient: 1, radicand: 11, imaginary: false),
    12: DisplayValue(coefficient: 2, radicand: 3, imaginary: false),
    13: DisplayValue(coefficient: 1, radicand: 13, imaginary: false),
    14: DisplayValue(coefficient: 1, radicand: 14, imaginary: false),
    15: DisplayValue(coefficient: 1, radicand: 15, imaginary: false),
    16: DisplayValue(coefficient: 4, radicand: 1, imaginary: false),
    17: DisplayValue(coefficient: 1, radicand: 17, imaginary: false),
    18: DisplayValue(coefficient: 3, radicand: 2, imaginary: false),
    19: DisplayValue(coefficient: 1, radicand: 19, imaginary: false),
    20: DisplayValue(coefficient: 2, radicand: 5, imaginary: false),
    21: DisplayValue(coefficient: 1, radicand: 21, imaginary: false),
    22: DisplayValue(coefficient: 1, radicand: 22, imaginary: false),
    23: DisplayValue(coefficient: 1, radicand: 23, imaginary: false),
    24: DisplayValue(coefficient: 2, radicand: 6, imaginary: false),
    25: DisplayValue(coefficient: 5, radicand: 1, imaginary: false),
    26: DisplayValue(coefficient: 1, radicand: 26, imaginary: false),
    27: DisplayValue(coefficient: 3, radicand: 3, imaginary: false),
    28: DisplayValue(coefficient: 2, radicand: 7, imaginary: false),
    29: DisplayValue(coefficient: 1, radicand: 29, imaginary: false),
    30: DisplayValue(coefficient: 1, radicand: 30, imaginary: false),
    31: DisplayValue(coefficient: 1, radicand: 31, imaginary: false),
    32: DisplayValue(coefficient: 4, radicand: 2, imaginary: false),
    33: DisplayValue(coefficient: 1, radicand: 33, imaginary: false),
    34: DisplayValue(coefficient: 1, radicand: 34, imaginary: false),
    35: DisplayValue(coefficient: 1, radicand: 35, imaginary: false),
    36: DisplayValue(coefficient: 6, radicand: 1, imaginary: false),
    37: DisplayValue(coefficient: 1, radicand: 37, imaginary: false),
    38: DisplayValue(coefficient: 1, radicand: 38, imaginary: false),
    39: DisplayValue(coefficient: 1, radicand: 39, imaginary: false),
    40: DisplayValue(coefficient: 2, radicand: 10, imaginary: false),
    41: DisplayValue(coefficient: 1, radicand: 41, imaginary: false),
    42: DisplayValue(coefficient: 1, radicand: 42, imaginary: false),
    43: DisplayValue(coefficient: 1, radicand: 43, imaginary: false),
    44: DisplayValue(coefficient: 2, radicand: 11, imaginary: false),
    45: DisplayValue(coefficient: 3, radicand: 5, imaginary: false),
    46: DisplayValue(coefficient: 1, radicand: 46, imaginary: false),
    47: DisplayValue(coefficient: 1, radicand: 47, imaginary: false),
    48: DisplayValue(coefficient: 4, radicand: 3, imaginary: false),
    49: DisplayValue(coefficient: 7, radicand: 1, imaginary: false),
    50: DisplayValue(coefficient: 5, radicand: 2, imaginary: false),
    51: DisplayValue(coefficient: 1, radicand: 51, imaginary: false),
    52: DisplayValue(coefficient: 2, radicand: 13, imaginary: false),
    53: DisplayValue(coefficient: 1, radicand: 53, imaginary: false),
    54: DisplayValue(coefficient: 3, radicand: 6, imaginary: false),
    55: DisplayValue(coefficient: 1, radicand: 55, imaginary: false),
    56: DisplayValue(coefficient: 2, radicand: 14, imaginary: false),
    57: DisplayValue(coefficient: 1, radicand: 57, imaginary: false),
    58: DisplayValue(coefficient: 1, radicand: 58, imaginary: false),
    59: DisplayValue(coefficient: 1, radicand: 59, imaginary: false),
    60: DisplayValue(coefficient: 2, radicand: 15, imaginary: false),
    61: DisplayValue(coefficient: 1, radicand: 61, imaginary: false),
    62: DisplayValue(coefficient: 1, radicand: 62, imaginary: false),
    63: DisplayValue(coefficient: 3, radicand: 7, imaginary: false),
    64: DisplayValue(coefficient: 8, radicand: 1, imaginary: false),
  };
}
