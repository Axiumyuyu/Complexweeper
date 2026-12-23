/// 图集加载与槽位映射。所有槽位矩形集中在这里。
library;

import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// 一个图集槽位的矩形定义。
class AtlasSlot {
  const AtlasSlot(this.x, this.y, this.w, this.h);

  final int x;
  final int y;
  final int w;
  final int h;

  Rect get rect => Rect.fromLTWH(x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble());
}

/// 加载完成（或空回退）的图集包。
class AtlasBundle {
  AtlasBundle({required this.color, required this.mono, required this.slots});

  final ui.Image? color;
  final ui.Image? mono;
  final Map<String, AtlasSlot> slots;

  /// 空图集：渲染层自动回退到 CustomPainter 绘制。
  factory AtlasBundle.empty() =>
      AtlasBundle(color: null, mono: null, slots: const <String, AtlasSlot>{});

  bool get hasImages => color != null && slots.isNotEmpty;

  /// 取给定主题下的图像。
  ui.Image? imageFor(bool monochrome) => monochrome ? mono : color;

  /// 取槽位；不存在返回 null。
  AtlasSlot? slot(String name) => slots[name];

  /// 槽位对应的源矩形。
  Rect? sourceRect(String name) {
    final s = slots[name];
    return s?.rect;
  }
}

/// 从 assets 加载图集（JSON + 两张 PNG）。
class AtlasLoader {
  const AtlasLoader._();

  static const String colorAsset = 'assets/atlas_color.png';
  static const String monoAsset = 'assets/atlas_mono.png';
  static const String jsonAsset = 'assets/atlas.json';

  /// 加载图集；失败时返回 [AtlasBundle.empty]。
  static Future<AtlasBundle> load() async {
    try {
      final jsonText = await rootBundle.loadString(jsonAsset);
      final decoded = jsonDecode(jsonText) as Map<String, dynamic>;
      final slots = <String, AtlasSlot>{};
      for (final raw in decoded['slots'] as List<dynamic>) {
        final m = raw as Map<String, dynamic>;
        slots[m['name'] as String] = AtlasSlot(
          (m['x'] as num).toInt(),
          (m['y'] as num).toInt(),
          (m['w'] as num).toInt(),
          (m['h'] as num).toInt(),
        );
      }
      final color = await _decode(colorAsset);
      final mono = await _decode(monoAsset);
      return AtlasBundle(color: color, mono: mono, slots: slots);
    } on Object {
      return AtlasBundle.empty();
    }
  }

  static Future<ui.Image> _decode(String path) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }
}

/// 仅从 JSON 构造槽位（无图像，用于确定性映射测试）。
Map<String, AtlasSlot> parseSlots(String jsonText) {
  final decoded = jsonDecode(jsonText) as Map<String, dynamic>;
  final slots = <String, AtlasSlot>{};
  for (final raw in decoded['slots'] as List<dynamic>) {
    final m = raw as Map<String, dynamic>;
    slots[m['name'] as String] = AtlasSlot(
      (m['x'] as num).toInt(),
      (m['y'] as num).toInt(),
      (m['w'] as num).toInt(),
      (m['h'] as num).toInt(),
    );
  }
  return slots;
}
