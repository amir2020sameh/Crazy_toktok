import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'game.dart';
import 'models.dart';
import 'sprites.dart';

Color shade(Color c, double amount) {
  final hsl = HSLColor.fromColor(c);
  return hsl.withLightness((hsl.lightness + amount).clamp(0.0, 1.0).toDouble()).toColor();
}

Color _l(Color a, Color b, double t) => Color.lerp(a, b, t) ?? a;

/// بيغمّق اللون بالليل
Color _dim(Color c, double night, [double k = 0.5]) => _l(c, const Color(0xFF0C0C18), night * k);

/// رسمة السواق (صدر + راس) - للصورة الصغيرة في القائمة
void drawDriverBust(Canvas c, Offset o, double r, Driver d) {
  final p = Paint();
  p.color = d.shirt;
  c.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(o.dx, o.dy + r * 1.9), width: r * 3.4, height: r * 2.2),
      Radius.circular(r * 0.8),
    ),
    p,
  );
  p.color = d.skin;
  c.drawCircle(o, r, p);
  c.drawCircle(Offset(o.dx - r, o.dy + r * 0.1), r * 0.2, p);
  c.drawCircle(Offset(o.dx + r, o.dy + r * 0.1), r * 0.2, p);
  p.color = d.hat;
  c.drawArc(Rect.fromCircle(center: o, radius: r * 1.08), math.pi * 0.95, math.pi * 1.1, true, p);
  p.color = const Color(0xFF3E2723);
  c.drawCircle(Offset(o.dx - r * 0.3, o.dy + r * 0.12), r * 0.09, p);
  c.drawCircle(Offset(o.dx + r * 0.3, o.dy + r * 0.12), r * 0.09, p);
  p
    ..style = PaintingStyle.stroke
    ..strokeWidth = r * 0.07;
  c.drawArc(
    Rect.fromCenter(center: Offset(o.dx, o.dy + r * 0.36), width: r * 0.6, height: r * 0.35),
    0,
    math.pi,
    false,
    p,
  );
}

class DriverAvatarPainter extends CustomPainter {
  final Driver driver;
  DriverAvatarPainter(this.driver);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(center, size.width / 2, Paint()..color = const Color(0x33FFFFFF));
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: center, radius: size.width / 2)));
    drawDriverBust(canvas, Offset(size.width / 2, size.height * 0.42), size.width * 0.19, driver);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant DriverAvatarPainter old) => old.driver != driver;
}

/// معاينة التوكتوك 3D في القائمة (بتلف يمين وشمال)
class TukPreviewPainter extends CustomPainter {
  final Driver driver;
  final Color color;
  final ValueNotifier<double> yaw;
  TukPreviewPainter(this.driver, this.color, this.yaw) : super(repaint: yaw);

  @override
  void paint(Canvas canvas, Size size) {
    final by = size.height * 0.80;
    final tw = math.min(size.width * 0.40, size.height * 0.62);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(size.width / 2, by + 4), width: tw * 2.1, height: tw * 0.42),
      Paint()..color = const Color(0x22FFFFFF),
    );
    final a = yaw.value.clamp(-27.0, 27.0).toDouble();
    final frame = (a / 9).round() + 3;
    final rem = a - (frame - 3) * 9.0;
    drawVehicle(canvas, 'tuk', frame, size.width / 2, by, tw, color,
        driver: driver, tilt: rem * math.pi / 180 * 0.35);
  }

  @override
  bool shouldRepaint(covariant TukPreviewPainter old) => old.driver != driver || old.color != color;
}

class _Seg {
  double x1 = 0, y1 = 0, w1 = 0, x2 = 0, y2 = 0, w2 = 0, sc1 = 0, sc2 = 0;
  bool ok = false;
  int idx = 0;
}

class _Glow {
  final double cx, by, tw;
  _Glow(this.cx, this.by, this.tw);
}

class _SkyB {
  final double x, bw, bh;
  final bool minaret;
  _SkyB(this.x, this.bw, this.bh, this.minaret);
}

Color _groundA(District d) {
  switch (d) {
    case District.downtown:
      return const Color(0xFF8F8B83);
    case District.market:
      return const Color(0xFFB58E5C);
    case District.old:
      return const Color(0xFFC9A26C);
    case District.corniche:
      return const Color(0xFF6FA24A);
    case District.suburb:
      return const Color(0xFFD8B26E);
  }
}

Color _groundB(District d) {
  switch (d) {
    case District.downtown:
      return const Color(0xFF86827A);
    case District.market:
      return const Color(0xFFAA8452);
    case District.old:
      return const Color(0xFFBE9660);
    case District.corniche:
      return const Color(0xFF659843);
    case District.suburb:
      return const Color(0xFFCDA663);
  }
}

class GamePainter extends CustomPainter {
  final Game g;
  GamePainter(this.g);

  static List<_SkyB>? _skyCache;
  static double _skyPeriod = 0;

  @override
  bool shouldRepaint(covariant GamePainter old) => true;

  double _zOf(Object o) {
    if (o is Prop) return o.z;
    if (o is Car) return o.z;
    return (o as SpotView).z;
  }

  void _quad(Canvas c, Paint p, double x1, double y1, double w1, double x2, double y2, double w2) {
    final path = Path()
      ..moveTo(x1 - w1, y1)
      ..lineTo(x2 - w2, y2)
      ..lineTo(x2 + w2, y2)
      ..lineTo(x1 + w1, y1)
      ..close();
    c.drawPath(path, p);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final horizon = h * 0.40;
    final night = g.night;
    canvas.save();
    if (g.shake > 0) {
      canvas.translate(math.sin(g.clock * 60) * g.shake * 12, math.cos(g.clock * 47) * g.shake * 9);
    }

    _sky(canvas, w, horizon, night);
    canvas.drawRect(Rect.fromLTWH(-30, horizon, w + 60, h - horizon + 30),
        Paint()..color = _dim(_groundA(District.suburb), night));

    final roadA = _dim(const Color(0xFF4A4A4A), night, 0.6);
    final roadB = _dim(const Color(0xFF454545), night, 0.6);
    final rumbleA = _dim(const Color(0xFFC62828), night, 0.6);
    final rumbleB = _dim(const Color(0xFFF5F5F5), night, 0.6);
    final laneC = _dim(const Color(0xCCFFFFFF), night, 0.5);
    final walkC = _dim(const Color(0xFFB9B4A8), night, 0.6);

    // حساب القطع
    final base = (g.pos / segLen).floor();
    final basePercent = (g.pos % segLen) / segLen;
    final segs = <_Seg>[];
    double x = 0;
    double dx = -g.curveSeg(base) * basePercent;
    for (int n = 0; n < drawDist; n++) {
      final idx = base + n;
      final s = _Seg()..idx = idx;
      final z1 = idx * segLen - g.pos;
      final z2 = z1 + segLen;
      if (z1 > camDepth) {
        final s1 = camDepth / z1;
        final s2 = camDepth / z2;
        s.sc1 = s1;
        s.sc2 = s2;
        s.x1 = w / 2 + s1 * (x - g.playerX * roadW) * w / 2;
        s.x2 = w / 2 + s2 * (x + dx - g.playerX * roadW) * w / 2;
        s.y1 = horizon + s1 * camH * h / 2;
        s.y2 = horizon + s2 * camH * h / 2;
        s.w1 = s1 * roadW * w / 2;
        s.w2 = s2 * roadW * w / 2;
        s.ok = true;
      }
      segs.add(s);
      x += dx;
      dx += g.curveSeg(idx);
    }

    // الطرق الفرعية عند المفارق + خطوط المشاة
    final altMap = <int, List<List<double>>>{};
    final crossN = <int>{};
    for (final j in g.junctions) {
      final J = (j.zJ / segLen).round();
      if (J - base < -60 || J - base > drawDist + 5) continue;
      final cn = J - 3 - base;
      if (cn >= 1 && cn < drawDist) crossN.add(cn);
      for (final a in j.alts) {
        final off = g.altOffsets(j, a, 52);
        for (int k = 0; k < 52; k++) {
          final n = J + k - base;
          if (n >= 1 && n < drawDist) {
            (altMap[n] ??= <List<double>>[]).add([off[0][k], off[1][k]]);
          }
        }
      }
    }

    // توزيع العناصر على القطع
    final buckets = <int, List<Object>>{};
    void add(double z, Object o) {
      final n = (z / segLen).floor() - base;
      if (n >= 1 && n < drawDist) {
        (buckets[n] ??= <Object>[]).add(o);
      }
    }

    for (final pr in g.props) {
      add(pr.z, pr);
    }
    for (final c in g.cars) {
      add(c.z, c);
    }
    final tv = g.targetView;
    if (tv != null) add(tv.z, tv);

    final glows = <_Glow>[];
    final lamps = <Offset>[];
    final p = Paint()..isAntiAlias = false;
    for (int n = drawDist - 1; n >= 1; n--) {
      final s = segs[n];
      if (!s.ok) continue;
      final d = g.districtSeg(s.idx);

      // الأرض
      p.color = _dim((s.idx ~/ 4) % 2 == 0 ? _groundA(d) : _groundB(d), night);
      canvas.drawRect(Rect.fromLTRB(-30, s.y2, w + 30, s.y1 + 1), p);

      // النيل
      final ws = g.waterSideSeg(s.idx);
      if (ws != 0) {
        p.color = _dim((s.idx ~/ 3) % 2 == 0 ? const Color(0xFF2F8FC8) : const Color(0xFF3A9AD3), night, 0.75);
        final sgn = ws.toDouble();
        final path = Path()
          ..moveTo(s.x1 + sgn * s.w1 * 1.62, s.y1 + 1)
          ..lineTo(s.x2 + sgn * s.w2 * 1.62, s.y2)
          ..lineTo(sgn > 0 ? w + 40 : -40, s.y2)
          ..lineTo(sgn > 0 ? w + 40 : -40, s.y1 + 1)
          ..close();
        canvas.drawPath(path, p);
      }

      // الرصيف
      if (d != District.suburb) {
        p.color = walkC;
        _quad(canvas, p, s.x1, s.y1, s.w1 * 1.5, s.x2, s.y2, s.w2 * 1.5);
      }

      // الشوارع الفرعية
      final alts = altMap[n];
      if (alts != null) {
        for (final a in alts) {
          final ax1 = s.x1 + s.sc1 * a[0] * w / 2;
          final ax2 = s.x2 + s.sc2 * a[1] * w / 2;
          p.color = (s.idx ~/ 2) % 2 == 0 ? rumbleA : rumbleB;
          _quad(canvas, p, ax1, s.y1, s.w1 * 1.1, ax2, s.y2, s.w2 * 1.1);
          p.color = (s.idx ~/ 4) % 2 == 0 ? roadA : roadB;
          _quad(canvas, p, ax1, s.y1, s.w1, ax2, s.y2, s.w2);
          if ((s.idx ~/ 3) % 2 == 0) {
            p.color = laneC;
            _quad(canvas, p, ax1, s.y1, s.w1 * 0.02, ax2, s.y2, s.w2 * 0.02);
          }
        }
      }

      // الطريق الأساسي
      p.color = (s.idx ~/ 2) % 2 == 0 ? rumbleA : rumbleB;
      _quad(canvas, p, s.x1, s.y1, s.w1 * 1.1, s.x2, s.y2, s.w2 * 1.1);
      p.color = (s.idx ~/ 4) % 2 == 0 ? roadA : roadB;
      _quad(canvas, p, s.x1, s.y1, s.w1, s.x2, s.y2, s.w2);
      if ((s.idx ~/ 3) % 2 == 0) {
        p.color = laneC;
        for (final o in const [-0.33, 0.33]) {
          _quad(canvas, p, s.x1 + o * s.w1, s.y1, s.w1 * 0.02, s.x2 + o * s.w2, s.y2, s.w2 * 0.02);
        }
      }
      if (crossN.contains(n)) {
        p.color = laneC;
        for (int i = 0; i < 8; i++) {
          final t = -0.86 + i * 0.246;
          _quad(canvas, p, s.x1 + t * s.w1, s.y1, s.w1 * 0.07, s.x2 + t * s.w2, s.y2, s.w2 * 0.07);
        }
      }

      final items = buckets[n];
      if (items != null) {
        for (final o in items) {
          final pct = ((_zOf(o) - s.idx * segLen) / segLen).clamp(0.0, 1.0).toDouble();
          final cx = s.x1 + (s.x2 - s.x1) * pct;
          final cy = s.y1 + (s.y2 - s.y1) * pct;
          final cw = s.w1 + (s.w2 - s.w1) * pct;
          if (o is Prop) {
            _drawProp(canvas, o, cx, cy, cw, night, lamps);
          } else if (o is Car) {
            final tw = o.width * cw;
            final sx = cx + o.x * cw;
            final isTuk = o.kind == 5;
            drawVehicle(canvas, kindSprite[o.kind], isTuk ? 3 : 0, sx, cy, tw, o.color,
                driver: isTuk ? drivers[o.driverIdx] : null);
            if (night > 0.12 && tw > 6) glows.add(_Glow(sx, cy, tw));
          } else if (o is SpotView) {
            _drawSpot(canvas, o, cx, cy, cw);
          }
        }
      }
    }

    // الليل
    if (night > 0.01) {
      canvas.drawRect(
        Rect.fromLTWH(-30, -30, w + 60, h + 60),
        Paint()..color = const Color(0xFF070B24).withAlpha((night * 150).round()),
      );
      // نور أعمدة الإنارة
      for (final lp in lamps) {
        final r = 14.0;
        canvas.drawCircle(
          lp,
          r,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = ui.Gradient.radial(
              lp,
              r,
              [const Color(0xFFFFD27A).withAlpha((night * 200).round()), const Color(0x00FFD27A)],
            ),
        );
      }
    }

    // التوكتوك بتاعنا
    final sp = (g.speed / g.maxSpeed).clamp(0.0, 1.0).toDouble();
    final curve = g.curveSeg((g.playerZ / segLen).floor());
    double yaw = g.steer * 20 * (0.35 + 0.65 * sp) + curve * 3.0 * sp;
    yaw = yaw.clamp(-27.0, 27.0).toDouble();
    final frame = (yaw / 9).round() + 3;
    final rem = yaw - (frame - 3) * 9.0;
    final tw = w * 0.25;
    final gy = h * 0.87;

    if (night > 0.12) {
      final a = (night * 0.55).clamp(0.0, 1.0).toDouble();
      final topY = horizon + (gy - horizon) * 0.35;
      final cone = Path()
        ..moveTo(w / 2 - tw * 0.3, gy - tw * 0.55)
        ..lineTo(w / 2 + tw * 0.3, gy - tw * 0.55)
        ..lineTo(w / 2 + tw * 1.5, topY)
        ..lineTo(w / 2 - tw * 1.5, topY)
        ..close();
      canvas.drawPath(
        cone,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(w / 2, gy - tw * 0.55),
            Offset(w / 2, topY),
            [const Color(0xFFFFF3C4).withAlpha((a * 150).round()), const Color(0x00FFF3C4)],
          ),
      );
    }

    final blink = g.invuln > 0 && (g.clock * 14).floor() % 2 == 0;
    if (!blink) {
      final bounce = (math.sin(g.clock * 38) * 2.2 * sp).abs();
      canvas.save();
      canvas.translate(0, -bounce);
      drawVehicle(canvas, 'tuk', frame, w / 2, gy, tw, g.tukColor,
          driver: g.driver, tilt: rem * math.pi / 180 * 0.4);
      canvas.restore();
    }
    if (night > 0.12) glows.add(_Glow(w / 2, gy, tw));

    if (night > 0.12) {
      for (final gl in glows) {
        for (final sgn in const [-1.0, 1.0]) {
          final c = Offset(gl.cx + sgn * gl.tw * 0.30, gl.by - gl.tw * 0.45);
          final r = gl.tw * 0.22;
          canvas.drawCircle(
            c,
            r,
            Paint()
              ..blendMode = BlendMode.plus
              ..shader = ui.Gradient.radial(
                c,
                r,
                [const Color(0xFFFF3A2A).withAlpha((night * 230).round()), const Color(0x00FF3A2A)],
              ),
          );
        }
      }
    }

    // فينييت خفيف
    canvas.drawRect(
      Rect.fromLTWH(-30, -30, w + 60, h + 60),
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(w / 2, h * 0.55),
          h * 0.75,
          const [Color(0x00000000), Color(0x44000000)],
          const [0.6, 1.0],
        ),
    );
    canvas.restore();
  }

  List<_SkyB> _skyline(double period) {
    final cached = _skyCache;
    if (cached != null && _skyPeriod == period) return cached;
    final rnd = math.Random(5);
    final out = <_SkyB>[];
    double x = 0;
    while (x < period) {
      final bw = 18 + rnd.nextDouble() * 36;
      final bh = 10 + rnd.nextDouble() * 55;
      out.add(_SkyB(x, bw, bh, rnd.nextInt(7) == 0));
      x += bw + rnd.nextDouble() * 5;
    }
    _skyCache = out;
    _skyPeriod = period;
    return out;
  }

  void _sky(Canvas canvas, double w, double horizon, double night) {
    final top = _l(const Color(0xFF3FA9F5), const Color(0xFF070B2A), night);
    final bot = _l(const Color(0xFFFFE0B2), const Color(0xFF3A2A5A), night);
    canvas.drawRect(
      Rect.fromLTWH(-30, -30, w + 60, horizon + 30),
      Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, horizon), [top, bot]),
    );
    final period = w * 2.2;
    final off = ((g.skyShift % period) + period) % period;
    if (night > 0.2) {
      final rs = math.Random(11);
      final sp = Paint()..color = Colors.white.withAlpha((night * 255).round());
      for (int i = 0; i < 40; i++) {
        final sx = (rs.nextDouble() * period - off * 0.3 + period) % period;
        if (sx < w) {
          canvas.drawCircle(Offset(sx, rs.nextDouble() * horizon * 0.8), 0.7 + rs.nextDouble(), sp);
        } else {
          rs.nextDouble();
        }
      }
    }
    final sunX = ((w * 0.72 - off * 0.3) % w + w) % w;
    canvas.drawCircle(
      Offset(sunX, horizon * 0.62),
      30,
      Paint()..color = const Color(0xFFFFF59D).withAlpha(((1 - night) * 205).round()),
    );
    if (night > 0.2) {
      canvas.drawCircle(Offset(((w * 0.25 - off * 0.3) % w + w) % w, horizon * 0.35), 20,
          Paint()..color = const Color(0xFFF3F0DC).withAlpha((night * 255).round()));
    }
    final sk = Paint()..color = _l(const Color(0xFFB59A7A), const Color(0xFF191528), night);
    final list = _skyline(period);
    for (int m = 0; m < 2; m++) {
      for (final b in list) {
        final px = b.x - off + m * period;
        if (px > w + 10 || px + b.bw < -10) continue;
        canvas.drawRect(Rect.fromLTWH(px, horizon - b.bh, b.bw, b.bh + 2), sk);
        if (b.minaret) {
          canvas.drawRect(Rect.fromLTWH(px + b.bw / 2 - 2, horizon - b.bh - 26, 4, 28), sk);
          canvas.drawCircle(Offset(px + b.bw / 2, horizon - b.bh - 28), 4, sk);
        }
      }
    }
  }

  void _drawProp(Canvas canvas, Prop p, double cx, double by, double cw, double night, List<Offset> lamps) {
    final sx = cx + p.x * cw;
    final pw = p.w * cw;
    final ph = p.h * cw;
    if (pw < 1.2) return;
    final paint = Paint();
    switch (p.kind) {
      case PropKind.building:
        final bc = _dim(p.color, night, 0.6);
        paint.color = bc;
        canvas.drawRect(Rect.fromLTWH(sx - pw / 2, by - ph, pw, ph), paint);
        paint.color = shade(bc, -0.14);
        canvas.drawRect(Rect.fromLTWH(sx - pw / 2, by - ph, pw, ph * 0.06), paint);
        if (pw > 12) {
          const cols = 3;
          final rows = math.min(9, math.max(2, (p.h * 1.3).floor()));
          final cellW = pw / cols;
          final cellH = (ph * 0.8) / rows;
          for (int r = 0; r < rows; r++) {
            for (int c = 0; c < cols; c++) {
              final lit = ((r * 7 + c * 13 + p.seed) % 100) < (12 + night * 75);
              paint.color = lit ? const Color(0xFFFFE27A) : const Color(0xFF455A64);
              canvas.drawRect(
                Rect.fromLTWH(
                  sx - pw / 2 + c * cellW + cellW * 0.22,
                  by - ph * 0.9 + r * cellH + cellH * 0.2,
                  cellW * 0.55,
                  cellH * 0.55,
                ),
                paint,
              );
            }
          }
          paint.color = p.color2;
          canvas.drawRect(Rect.fromLTWH(sx - cellW * 0.3, by - cellH * 0.9, cellW * 0.6, cellH * 0.9), paint);
        }
        break;
      case PropKind.house:
        paint.color = _dim(p.color, night, 0.6);
        canvas.drawRect(Rect.fromLTWH(sx - pw / 2, by - ph, pw, ph), paint);
        paint.color = _dim(const Color(0xFF8D6E63), night, 0.6);
        canvas.drawRect(Rect.fromLTWH(sx - pw / 2 - pw * 0.04, by - ph - ph * 0.07, pw * 1.08, ph * 0.1), paint);
        paint.color = p.color2;
        canvas.drawRect(Rect.fromLTWH(sx - pw * 0.12, by - ph * 0.55, pw * 0.24, ph * 0.55), paint);
        paint.color = night > 0.3 ? const Color(0xFFFFE27A) : const Color(0xFF455A64);
        canvas.drawRect(Rect.fromLTWH(sx + pw * 0.2, by - ph * 0.75, pw * 0.2, ph * 0.25), paint);
        canvas.drawRect(Rect.fromLTWH(sx - pw * 0.4, by - ph * 0.75, pw * 0.2, ph * 0.25), paint);
        break;
      case PropKind.minaret:
        paint.color = _dim(p.color, night, 0.6);
        canvas.drawRect(Rect.fromLTWH(sx - pw * 0.35, by - ph * 0.75, pw * 0.7, ph * 0.75), paint);
        canvas.drawRect(Rect.fromLTWH(sx - pw * 0.6, by - ph * 0.76, pw * 1.2, ph * 0.03), paint);
        canvas.drawRect(Rect.fromLTWH(sx - pw * 0.25, by - ph * 0.95, pw * 0.5, ph * 0.2), paint);
        paint.color = p.color2;
        final cap = Path()
          ..moveTo(sx - pw * 0.32, by - ph * 0.95)
          ..lineTo(sx, by - ph * 1.08)
          ..lineTo(sx + pw * 0.32, by - ph * 0.95)
          ..close();
        canvas.drawPath(cap, paint);
        paint.color = const Color(0xFFFFD54F);
        canvas.drawCircle(Offset(sx, by - ph * 1.1), math.max(1.0, pw * 0.08), paint);
        break;
      case PropKind.lamp:
        paint
          ..color = _dim(const Color(0xFF37474F), night, 0.4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, pw * 0.5)
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(sx, by), Offset(sx, by - ph), paint);
        final dirx = p.x > 0 ? -1.0 : 1.0;
        final head = Offset(sx + dirx * ph * 0.32, by - ph * 1.0);
        canvas.drawLine(Offset(sx, by - ph), head, paint);
        paint
          ..style = PaintingStyle.fill
          ..color = night > 0.25 ? const Color(0xFFFFE9A8) : const Color(0xFFCFD8DC);
        canvas.drawCircle(head, math.max(1.2, pw * 0.5), paint);
        if (night > 0.25 && pw > 2) lamps.add(head);
        break;
      case PropKind.palm:
        paint.color = const Color(0xFF8D6E63);
        final trunkW = math.max(2.0, pw * 0.18);
        canvas.drawRect(Rect.fromLTWH(sx - trunkW / 2, by - ph * 0.85, trunkW, ph * 0.85), paint);
        paint
          ..color = _dim(const Color(0xFF2E7D32), night, 0.7)
          ..strokeWidth = math.max(1.5, pw * 0.09)
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        final top = Offset(sx, by - ph * 0.85);
        for (final a in const [-2.7, -2.2, -1.57, -0.94, -0.44]) {
          final tip = Offset(top.dx + math.cos(a) * pw * 0.55, top.dy + math.sin(a) * pw * 0.35 + pw * 0.25);
          canvas.drawLine(top, tip, paint);
        }
        break;
      case PropKind.tree:
        paint.color = const Color(0xFF6D4C41);
        canvas.drawRect(Rect.fromLTWH(sx - pw * 0.08, by - ph * 0.5, pw * 0.16, ph * 0.5), paint);
        paint.color = _dim(const Color(0xFF388E3C), night, 0.7);
        canvas.drawCircle(Offset(sx, by - ph * 0.65), pw * 0.5, paint);
        break;
      case PropKind.stall:
        paint.color = p.color;
        canvas.drawRect(Rect.fromLTWH(sx - pw / 2, by - ph, pw, ph), paint);
        const stripes = 5;
        final sw = pw / stripes;
        for (int i = 0; i < stripes; i++) {
          paint.color = i.isEven ? p.color2 : Colors.white;
          canvas.drawRect(Rect.fromLTWH(sx - pw / 2 + i * sw, by - ph, sw, ph * 0.28), paint);
        }
        paint.color = const Color(0xFF5D4037);
        canvas.drawRect(Rect.fromLTWH(sx - pw / 2, by - ph * 0.3, pw, ph * 0.3), paint);
        break;
    }
  }

  void _drawSpot(Canvas canvas, SpotView t, double cx, double by, double cw) {
    final pulse = 0.5 + 0.5 * math.sin(g.clock * 5);
    final rx = math.max(4.0, 0.42 * cw);
    final ry = rx * 0.3;
    final sx = cx + t.x * cw;
    final col = t.color;

    final beamH = math.max(50.0, cw * 3.2);
    final beam = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, by),
        Offset(0, by - beamH),
        [col.withAlpha(140), col.withAlpha(0)],
      );
    canvas.drawRect(Rect.fromLTWH(sx - rx * 0.85, by - beamH, rx * 1.7, beamH), beam);

    canvas.drawOval(
      Rect.fromCenter(center: Offset(sx, by), width: rx * 2, height: ry * 2),
      Paint()..color = col.withAlpha((64 + 50 * pulse).round()),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(sx, by), width: rx * 2, height: ry * 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.0, rx * 0.12)
        ..color = col,
    );

    final sx2 = cx + t.figX * cw;
    final fh = 0.5 * cw;
    final fw = 0.14 * cw;
    final paint = Paint();
    if (t.pickup) {
      paint.color = const Color(0xFF37474F);
      canvas.drawRect(Rect.fromLTWH(sx2 - fw * 0.4, by - fh * 0.4, fw * 0.8, fh * 0.4), paint);
      paint.color = t.shirt;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(sx2 - fw / 2, by - fh * 0.88, fw, fh * 0.5),
          Radius.circular(fw * 0.3),
        ),
        paint,
      );
      paint.color = const Color(0xFFFFCC80);
      canvas.drawCircle(Offset(sx2, by - fh * 0.96), fw * 0.32, paint);
      final wave = math.sin(g.clock * 8) * 0.5;
      paint
        ..color = t.shirt
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, fw * 0.18)
        ..strokeCap = StrokeCap.round;
      final dir = t.figX > 0 ? -1.0 : 1.0;
      canvas.drawLine(
        Offset(sx2 + dir * fw * 0.5, by - fh * 0.8),
        Offset(sx2 + dir * fw * 0.9, by - fh * (1.1 + wave * 0.25)),
        paint,
      );
    } else {
      paint
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, fw * 0.15);
      canvas.drawLine(Offset(sx2, by), Offset(sx2, by - fh * 1.6), paint);
      paint
        ..style = PaintingStyle.fill
        ..color = const Color(0xFFFF5252);
      final path = Path()
        ..moveTo(sx2, by - fh * 1.6)
        ..lineTo(sx2 + fw * 1.4, by - fh * 1.4)
        ..lineTo(sx2, by - fh * 1.2)
        ..close();
      canvas.drawPath(path, paint);
    }
  }
}

/// خريطة صغيرة للمدينة
class MiniMapPainter extends CustomPainter {
  final Game g;
  MiniMapPainter(this.g);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)),
      Paint()..color = const Color(0xB0101820),
    );
    const pad = 14.0;
    final cell = (size.width - 2 * pad) / (CityMap.cols - 1);
    Offset pt(double c, double r) => Offset(pad + c * cell, pad + r * cell);
    Offset nodePt(int n) => pt(CityMap.nodeCol(n).toDouble(), CityMap.nodeRow(n).toDouble());

    final road = Paint()
      ..color = const Color(0x55FFFFFF)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final e in g.map.edges) {
      canvas.drawLine(nodePt(e.a), nodePt(e.b), road);
    }
    final hi = Paint()
      ..color = const Color(0xFFFFD54F)
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    for (final p in g.route.take(2)) {
      canvas.drawLine(nodePt(p.edge.a), nodePt(p.edge.b), hi);
    }

    final t = g.target;
    if (t != null) {
      final m = g.spotMapPos(t);
      final c = pt(m.dx, m.dy);
      final pulse = 0.5 + 0.5 * math.sin(g.clock * 6);
      canvas.drawCircle(c, 7 + 3 * pulse, Paint()..color = t.color.withAlpha(90));
      canvas.drawCircle(c, 4.5, Paint()..color = t.color);
    }

    final pm = g.mapPos;
    final pc = pt(pm.dx, pm.dy);
    canvas.save();
    canvas.translate(pc.dx, pc.dy);
    canvas.rotate(g.mapHeading * math.pi / 2);
    final arrow = Path()
      ..moveTo(0, -7)
      ..lineTo(5, 6)
      ..lineTo(0, 3)
      ..lineTo(-5, 6)
      ..close();
    canvas.drawPath(arrow, Paint()..color = Colors.white);
    canvas.drawPath(
      arrow,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFF0288D1),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant MiniMapPainter old) => true;
}

/// عداد السرعة
class SpeedoPainter extends CustomPainter {
  final double frac; // 0..1
  final String label;
  SpeedoPainter(this.frac, this.label);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 5;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(c, r + 4, Paint()..color = const Color(0x99000000));
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x33FFFFFF);
    const start = math.pi * 0.75;
    const sweep = math.pi * 1.5;
    canvas.drawArc(rect, start, sweep, false, track);
    final f = frac.clamp(0.0, 1.0).toDouble();
    final fill = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = Color.lerp(const Color(0xFF69F0AE), const Color(0xFFFF5252), f) ?? Colors.green;
    if (f > 0.005) canvas.drawArc(rect, start, sweep * f, false, fill);
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2 + 3));
    final tp2 = TextPainter(
      text: const TextSpan(text: 'كم/س', style: TextStyle(color: Colors.white70, fontSize: 10)),
      textDirection: TextDirection.rtl,
    )..layout();
    tp2.paint(canvas, c + Offset(-tp2.width / 2, 10));
  }

  @override
  bool shouldRepaint(covariant SpeedoPainter old) => old.frac != frac || old.label != label;
}
