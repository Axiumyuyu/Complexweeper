/// 棋盘绘制：优先使用图集（最近邻采样），无图集时回退到自绘。
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/board.dart';
import '../core/metric.dart';
import '../core/models.dart';
import 'atlas_loader.dart';

/// 双曲模式下独有、圆复数模式下不会出现的实部 Q 值（对应 `hnum_*` 槽位）。
const Set<int> hyperbolicOnlyRealQ = {3, 7, 12, 15, 21, 24, 35, 48};

/// 雷 / 旗 / 结局图标槽位名。
///
/// 双曲模式下虚号（+j / -j）使用 `h` 前缀槽位，实号仍用 `flag_1`、`mine_2` 等。
String mineSlotName(String base, MineType type, GameMode mode) {
  final suffix = type.index + 1;
  final hyperbolic = mode == GameMode.minkowski && type.imaginary;
  return '${hyperbolic ? 'h' : ''}${base}_$suffix';
}

/// 已翻开数字格应使用的数字槽位名；空白格返回 `blank`。
String openedCellSlot(Cell cell, GameMode mode) {
  if (cell.isBlank) return 'blank';
  return numberSlotName(mode, cell.neighborA, cell.neighborB);
}

/// 由周围净和 (a, b) 决定数字槽位名。
String numberSlotName(GameMode mode, int a, int b) {
  final q = Metric.q(mode.sigma, a, b);
  if (mode == GameMode.circular) return 'num_$q';
  if (q < 0) return 'hnum_${-q}_i';
  if (hyperbolicOnlyRealQ.contains(q)) return 'hnum_$q';
  return 'num_$q';
}

/// 供回退绘制使用的纯文本（双曲虚部使用 j）。
String displayText(DisplayValue value, GameMode mode) {
  final key = value.key;
  if (!value.imaginary) return key;
  final unit = mode.imaginaryUnit;
  return key.replaceAll('i', unit);
}

/// 某格在给定时刻应绘制的槽位名。
String? resolveCellSlot({
  required Board board,
  required int index,
  Set<int> preview = const <int>{},
}) {
  final cell = board.cellAtIndex(index);
  final mode = board.mode;
  final state = cell.state;

  if (board.isOver) {
    final mine = cell.mine;
    if (cell.revealedBoom && mine != null) {
      return mineSlotName('boom', mine, mode);
    }
    if (cell.correctMine && mine != null) {
      return mineSlotName('rightflag', mine, mode);
    }
    if (cell.wrongMine && mine != null) {
      return mineSlotName('wrong', mine, mode);
    }
    if (cell.missedMine && mine != null) {
      return mineSlotName('mine', mine, mode);
    }
    if (cell.wrongFlag) {
      final flag = state.flagType;
      return flag == null ? 'wrongblank' : mineSlotName('wrongflag', flag, mode);
    }
  }

  if (state == CellState.opened) {
    return openedCellSlot(cell, mode);
  }
  final flag = state.flagType;
  if (flag != null) {
    return mineSlotName('flag', flag, mode);
  }
  if (preview.contains(index)) return 'blank';
  return 'closed';
}

/// 棋盘视图。尺寸 = width×cellSize 与 height×cellSize。
class BoardView extends StatelessWidget {
  const BoardView({
    super.key,
    required this.board,
    required this.atlas,
    required this.monochrome,
    required this.cellSize,
    required this.boardRevision,
    this.preview = const <int>{},
  });

  final Board board;
  final AtlasBundle atlas;
  final bool monochrome;
  final double cellSize;
  final Set<int> preview;
  final int boardRevision;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size(board.width * cellSize, board.height * cellSize),
        painter: BoardPainter(
          board: board,
          atlas: atlas,
          monochrome: monochrome,
          cellSize: cellSize,
          preview: preview,
          boardRevision: board.revision,
        ),
      ),
    );
  }
}

/// 棋盘绘制器。
class BoardPainter extends CustomPainter {
  BoardPainter({
    required this.board,
    required this.atlas,
    required this.monochrome,
    required this.cellSize,
    required this.boardRevision,
    this.preview = const <int>{},
  });

  final Board board;
  final AtlasBundle atlas;
  final bool monochrome;
  final double cellSize;
  final Set<int> preview;
  final int boardRevision;

  @override
  void paint(Canvas canvas, Size size) {
    final image = atlas.imageFor(monochrome);
    final useAtlas = atlas.hasImages && image != null;
    final pixelPaint = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;

    for (var r = 0; r < board.height; r++) {
      for (var c = 0; c < board.width; c++) {
        final index = r * board.width + c;
        final dst = Rect.fromLTWH(c * cellSize, r * cellSize, cellSize, cellSize);
        final slotName = resolveCellSlot(board: board, index: index, preview: preview);
        final slot = slotName == null ? null : atlas.slots[slotName];
        if (useAtlas && slot != null) {
          canvas.drawImageRect(
            image,
            Rect.fromLTWH(
              slot.x.toDouble(),
              slot.y.toDouble(),
              slot.w.toDouble(),
              slot.h.toDouble(),
            ),
            dst,
            pixelPaint,
          );
        } else {
          _paintFallbackCell(canvas, dst, index, slotName);
        }
      }
    }
  }

  // ---- 自绘回退（无图集时保持可读） ----

  void _paintFallbackCell(Canvas canvas, Rect dst, int index, String? slotName) {
    final cell = board.cellAtIndex(index);
    final state = cell.state;
    final mode = board.mode;
    final scale = cellSize / 16.0;
    final previewCell = preview.contains(index);
    final opened = state == CellState.opened || previewCell;

    canvas.drawRect(
      dst,
      Paint()..color = opened ? const Color(0xFFC8C8C8) : const Color(0xFFBDBDBD),
    );
    if (!opened) {
      final light = Paint()
        ..color = const Color(0xFFFFFFFF)
        ..strokeWidth = math.max(1.0, 1.5 * scale);
      final dark = Paint()
        ..color = const Color(0xFF7A7A7A)
        ..strokeWidth = math.max(1.0, 1.5 * scale);
      canvas.drawLine(dst.topLeft, dst.topRight, light);
      canvas.drawLine(dst.topLeft, dst.bottomLeft, light);
      canvas.drawLine(dst.bottomLeft, dst.bottomRight, dark);
      canvas.drawLine(dst.topRight, dst.bottomRight, dark);
    }

    final flag = state.flagType;
    final mine = cell.mine;
    if (board.isOver) {
      if (cell.revealedBoom) {
        canvas.drawRect(dst, Paint()..color = const Color(0xFFC62828));
        _paintMine(canvas, dst, mine ?? MineType.realPos, mode, scale);
      } else if (cell.correctMine) {
        _paintFlag(canvas, dst, mine ?? MineType.realPos, mode, scale);
        _paintCheck(canvas, dst, scale);
      } else if (cell.wrongMine) {
        _paintMine(canvas, dst, mine ?? MineType.realPos, mode, scale);
        _paintCross(canvas, dst, scale);
      } else if (cell.missedMine) {
        _paintMine(canvas, dst, mine ?? MineType.realPos, mode, scale);
      } else if (cell.wrongFlag) {
        if (flag != null) _paintFlag(canvas, dst, flag, mode, scale);
        _paintCross(canvas, dst, scale);
      }
    } else if (state == CellState.closed && flag != null) {
      _paintFlag(canvas, dst, flag, mode, scale);
    }

    if (state == CellState.opened && !cell.isBlank) {
      _paintNumber(canvas, dst, cell, mode, scale);
    }
  }

  void _paintNumber(Canvas canvas, Rect dst, Cell cell, GameMode mode, double scale) {
    final value = cell.display(mode);
    final text = displayText(value, mode);
    final color = value.imaginary
        ? const Color(0xFFAD1457)
        : value.isZero
            ? const Color(0xFF424242)
            : const Color(0xFF1565C0);
    _paintText(canvas, dst, text, color, scale, maxFont: 11);
  }

  void _paintMine(Canvas canvas, Rect dst, MineType mine, GameMode mode, double scale) {
    final center = dst.center;
    final radius = dst.width * 0.26;
    final color = mine.imaginary ? const Color(0xFF7B1FA2) : const Color(0xFF212121);
    if (mine.imaginary) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.5, 2 * scale),
      );
      canvas.drawCircle(center, radius * 0.35, Paint()..color = color);
    } else {
      canvas.drawCircle(center, radius, Paint()..color = color);
      final spike = Paint()
        ..color = color
        ..strokeWidth = math.max(1.5, 2 * scale);
      for (var i = 0; i < 8; i++) {
        final angle = i * math.pi / 4;
        final dir = Offset(math.cos(angle), math.sin(angle));
        canvas.drawLine(center + dir * radius * 0.8, center + dir * radius * 1.45, spike);
      }
    }
  }

  void _paintFlag(Canvas canvas, Rect dst, MineType flag, GameMode mode, double scale) {
    final poleX = dst.center.dx + dst.width * 0.08;
    final top = dst.top + dst.height * 0.16;
    final bottom = dst.bottom - dst.height * 0.16;
    final pole = Paint()
      ..color = const Color(0xFF212121)
      ..strokeWidth = math.max(1.0, 1.5 * scale);
    canvas.drawLine(Offset(poleX, top), Offset(poleX, bottom), pole);
    final color = flag.imaginary
        ? const Color(0xFF7B1FA2)
        : (flag.sign > 0 ? const Color(0xFFD32F2F) : const Color(0xFF1976D2));
    final cloth = Path()
      ..moveTo(poleX, top)
      ..lineTo(poleX - dst.width * 0.42, top + dst.height * 0.17)
      ..lineTo(poleX, top + dst.height * 0.34)
      ..close();
    canvas.drawPath(cloth, Paint()..color = color);
    _paintText(canvas, dst, flag.symbol(mode), const Color(0xFFFFFFFF), scale, maxFont: 9);
  }

  void _paintCheck(Canvas canvas, Rect dst, double scale) {
    final path = Path()
      ..moveTo(dst.left + dst.width * 0.18, dst.top + dst.height * 0.52)
      ..lineTo(dst.left + dst.width * 0.42, dst.top + dst.height * 0.76)
      ..lineTo(dst.left + dst.width * 0.82, dst.top + dst.height * 0.22);
    canvas.drawPath(
      path,
      Paint()
        ..color = flagCheckColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, 2.5 * scale),
    );
  }

  void _paintCross(Canvas canvas, Rect dst, double scale) {
    final paint = Paint()
      ..color = const Color(0xFFD32F2F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, 2.5 * scale);
    canvas.drawLine(
      Offset(dst.left + dst.width * 0.2, dst.top + dst.height * 0.2),
      Offset(dst.right - dst.width * 0.2, dst.bottom - dst.height * 0.2),
      paint,
    );
    canvas.drawLine(
      Offset(dst.right - dst.width * 0.2, dst.top + dst.height * 0.2),
      Offset(dst.left + dst.width * 0.2, dst.bottom - dst.height * 0.2),
      paint,
    );
  }

  static const Color flagCheckColor = Color(0xFF2E7D32);

  void _paintText(
    Canvas canvas,
    Rect dst,
    String text,
    Color color,
    double scale, {
    double maxFont = 12,
  }) {
    final fontSize = math.min(maxFont * scale, dst.height * 0.72);
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 1,
    )..layout(maxWidth: dst.width);
    painter.paint(
      canvas,
      Offset(dst.center.dx - painter.width / 2, dst.center.dy - painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant BoardPainter oldDelegate) {
    return oldDelegate.boardRevision != boardRevision ||
        oldDelegate.board != board ||
        oldDelegate.monochrome != monochrome ||
        oldDelegate.cellSize != cellSize ||
        oldDelegate.atlas != atlas ||
        !setEqualsInt(oldDelegate.preview, preview);
  }

  static bool setEqualsInt(Set<int> a, Set<int> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (final v in a) {
      if (!b.contains(v)) return false;
    }
    return true;
  }
}
