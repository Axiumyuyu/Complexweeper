/// 顶部状态栏：双 LED 计数器、笑脸状态按钮与计时器。
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'atlas_loader.dart';

/// LED 字符到图集槽位名的映射。
String? ledSlotForChar(String ch) {
  if (ch == '-') return 'led_minus';
  if (ch == 'i') return 'led_i';
  if (ch == 'j') return 'led_j';
  if (ch == ' ') return 'led_blank';
  final code = ch.codeUnitAt(0);
  if (code >= 0x30 && code <= 0x39) return 'led_$ch';
  return null;
}

/// 单组发光二极管数字显示。
///
/// 有图集时按图集槽位绘制（最近邻），否则回退到等宽字体文本。
class LedDisplay extends StatelessWidget {
  const LedDisplay({
    super.key,
    required this.text,
    required this.atlas,
    required this.monochrome,
    this.scale = 1.0,
    this.semanticLabel,
  });

  final String text;
  final AtlasBundle atlas;
  final bool monochrome;
  final double scale;
  final String? semanticLabel;

  static const double _glyphW = 13;
  static const double _glyphH = 23;

  @override
  Widget build(BuildContext context) {
    final image = atlas.imageFor(monochrome);
    final useAtlas = atlas.hasImages && image != null;
    final foreground = monochrome ? const Color(0xFFF5F5F5) : const Color(0xFFFF5252);

    if (!useAtlas) {
      return Semantics(
        label: semanticLabel ?? text,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 4 * scale, vertical: 2 * scale),
          decoration: BoxDecoration(
            color: const Color(0xFF161616),
            borderRadius: BorderRadius.circular(2 * scale),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: foreground,
              fontFamily: 'monospace',
              fontWeight: FontWeight.bold,
              fontSize: 16 * scale,
              height: 1.1,
              letterSpacing: 1.5 * scale,
            ),
          ),
        ),
      );
    }

    final glyphs = <Widget>[];
    for (final ch in text.split('')) {
      final slotName = ledSlotForChar(ch);
      final slot = slotName == null ? null : atlas.slots[slotName];
      if (slot == null) {
        glyphs.add(SizedBox(width: _glyphW * scale, height: _glyphH * scale));
        continue;
      }
      glyphs.add(
        SizedBox(
          width: _glyphW * scale,
          height: _glyphH * scale,
          child: CustomPaint(
            painter: _SlotPainter(
              image: image,
              slot: slot,
              monochrome: monochrome,
            ),
          ),
        ),
      );
    }
    return Semantics(
      label: semanticLabel ?? text,
      child: Container(
        color: const Color(0xFF161616),
        padding: EdgeInsets.symmetric(horizontal: 1 * scale),
        child: Row(mainAxisSize: MainAxisSize.min, children: glyphs),
      ),
    );
  }
}

/// 把图集中的一个槽位画满整个区域。
class _SlotPainter extends CustomPainter {
  _SlotPainter({required this.image, required this.slot, required this.monochrome});

  final ui.Image image;
  final AtlasSlot slot;
  final bool monochrome;

  @override
  void paint(Canvas canvas, Size size) {
    final src = Rect.fromLTWH(
      slot.x.toDouble(),
      slot.y.toDouble(),
      slot.w.toDouble(),
      slot.h.toDouble(),
    );
    final dst = Offset.zero & size;
    canvas.drawImageRect(
      image,
      src,
      dst,
      Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(covariant _SlotPainter oldDelegate) =>
      oldDelegate.image != image ||
      oldDelegate.slot != slot ||
      oldDelegate.monochrome != monochrome;
}

/// 笑脸状态按钮：圆形像素脸，点击重开当前难度。
class FaceButton extends StatefulWidget {
  const FaceButton({
    super.key,
    required this.face,
    required this.onTap,
    required this.atlas,
    required this.monochrome,
    this.size = 34,
  });

  /// normal / down / scan / win / dead
  final String face;
  final VoidCallback onTap;
  final AtlasBundle atlas;
  final bool monochrome;
  final double size;

  @override
  State<FaceButton> createState() => _FaceButtonState();
}

class _FaceButtonState extends State<FaceButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final effective = _pressed ? 'down' : widget.face;
    final image = widget.atlas.imageFor(widget.monochrome);
    final slot = image == null ? null : widget.atlas.slots['face_$effective'];
    final side = widget.size;
    return Listener(
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: SizedBox(
          width: side,
          height: side,
          child: (image != null && slot != null)
              ? CustomPaint(painter: _SlotPainter(image: image, slot: slot, monochrome: widget.monochrome))
              : CustomPaint(painter: _FaceFallbackPainter(state: effective, monochrome: widget.monochrome)),
        ),
      ),
    );
  }
}

class _FaceFallbackPainter extends CustomPainter {
  _FaceFallbackPainter({required this.state, required this.monochrome});

  final String state;
  final bool monochrome;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = math.min(size.width, size.height) * 0.45;
    final faceColor = monochrome ? const Color(0xFFE0E0E0) : const Color(0xFFFFD54F);
    final ink = monochrome ? const Color(0xFF111111) : const Color(0xFF212121);
    canvas.drawCircle(c, r, Paint()..color = faceColor);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, r * 0.12)
        ..color = ink,
    );
    // 眼睛。
    final eyeY = c.dy - r * 0.28;
    final eyeDx = r * 0.38;
    final eyeR = r * 0.12;
    final eyePaint = Paint()..color = ink;
    if (state == 'dead') {
      final cross = Paint()
        ..color = ink
        ..strokeWidth = math.max(1.2, r * 0.11);
      for (final sx in [-1.0, 1.0]) {
        final e = Offset(c.dx + sx * eyeDx, eyeY);
        canvas.drawLine(e + Offset(-eyeR, -eyeR), e + Offset(eyeR, eyeR), cross);
        canvas.drawLine(e + Offset(eyeR, -eyeR), e + Offset(-eyeR, eyeR), cross);
      }
    } else if (state == 'win') {
      // 墨镜：两个黑方块 + 镜梁。
      final glasses = Paint()..color = ink;
      final lensW = r * 0.78;
      final lensH = r * 0.36;
      for (final sx in [-1.0, 1.0]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(c.dx + sx * r * 0.32, eyeY), width: lensW, height: lensH),
            Radius.circular(lensH * 0.3),
          ),
          glasses,
        );
      }
      canvas.drawLine(Offset(c.dx - r * 0.05, eyeY), Offset(c.dx + r * 0.05, eyeY), glasses);
      canvas.drawLine(Offset(c.dx - r * 0.62, eyeY), Offset(c.dx - r * 0.78, eyeY - r * 0.1), glasses);
      canvas.drawLine(Offset(c.dx + r * 0.62, eyeY), Offset(c.dx + r * 0.78, eyeY - r * 0.1), glasses);
    } else {
      canvas.drawCircle(Offset(c.dx - eyeDx, eyeY), eyeR, eyePaint);
      canvas.drawCircle(Offset(c.dx + eyeDx, eyeY), eyeR, eyePaint);
    }
    // 嘴。
    final mouthPaint = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, r * 0.11)
      ..strokeCap = StrokeCap.round;
    final mouthY = c.dy + r * 0.3;
    switch (state) {
      case 'win':
        final arc = Path()
          ..moveTo(c.dx - r * 0.45, mouthY)
          ..quadraticBezierTo(c.dx, mouthY + r * 0.55, c.dx + r * 0.45, mouthY);
        canvas.drawPath(arc, mouthPaint);
      case 'scan':
        canvas.drawCircle(Offset(c.dx, mouthY + r * 0.08), r * 0.24, mouthPaint);
      case 'dead':
        final arc = Path()
          ..moveTo(c.dx - r * 0.45, mouthY + r * 0.3)
          ..quadraticBezierTo(c.dx, mouthY - r * 0.3, c.dx + r * 0.45, mouthY + r * 0.3);
        canvas.drawPath(arc, mouthPaint);
      default:
        final arc = Path()
          ..moveTo(c.dx - r * 0.4, mouthY)
          ..quadraticBezierTo(c.dx, mouthY + r * 0.4, c.dx + r * 0.4, mouthY);
        canvas.drawPath(arc, mouthPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _FaceFallbackPainter oldDelegate) =>
      oldDelegate.state != state || oldDelegate.monochrome != monochrome;
}

/// 顶部状态栏整体：实部 LED | 笑脸 | 虚部 LED | 计时 LED。
class LedBar extends StatelessWidget {
  const LedBar({
    super.key,
    required this.realText,
    required this.imagText,
    required this.timeText,
    required this.face,
    required this.atlas,
    required this.monochrome,
    required this.onFaceTap,
  });

  final String realText;
  final String imagText;
  final String timeText;
  final String face;
  final AtlasBundle atlas;
  final bool monochrome;
  final VoidCallback onFaceTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 6,
      children: [
        LedDisplay(
          key: const Key('led-real'),
          text: realText,
          atlas: atlas,
          monochrome: monochrome,
          semanticLabel: '剩余实雷 $realText',
        ),
        FaceButton(
          key: const Key('face-btn'),
          face: face,
          onTap: onFaceTap,
          atlas: atlas,
          monochrome: monochrome,
          size: 36,
        ),
        LedDisplay(
          key: const Key('led-imag'),
          text: imagText,
          atlas: atlas,
          monochrome: monochrome,
          semanticLabel: '剩余虚雷 $imagText',
        ),
        LedDisplay(
          key: const Key('led-time'),
          text: timeText,
          atlas: atlas,
          monochrome: monochrome,
          semanticLabel: '计时 $timeText',
        ),
      ],
    );
  }
}
