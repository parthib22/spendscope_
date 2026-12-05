import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/analytics.dart';
import 'format.dart';
import 'theme.dart';
import 'widgets.dart';

// ───────────────────────── helpers ─────────────────────────

void _text(Canvas canvas, String s, Offset anchor, {double size = 10, Color color = AppColors.mute, FontWeight weight = FontWeight.w400, TextAlign align = TextAlign.center}) {
  final tp = TextPainter(
    text: TextSpan(text: s, style: TextStyle(fontFamily: kSansFamily, fontSize: size, color: color, fontWeight: weight)),
    textDirection: TextDirection.ltr,
  )..layout();
  final dx = switch (align) {
    TextAlign.right || TextAlign.end => -tp.width,
    TextAlign.left || TextAlign.start => 0.0,
    _ => -tp.width / 2,
  };
  tp.paint(canvas, Offset(anchor.dx + dx, anchor.dy - tp.height));
}

Path _smooth(List<Offset> pts) {
  final p = Path();
  for (var i = 0; i < pts.length; i++) {
    if (i == 0) {
      p.moveTo(pts[i].dx, pts[i].dy);
    } else {
      p.lineTo(pts[i].dx, pts[i].dy);
    }
  }
  return p;
}

Path _partial(Path full, double t) {
  final out = Path();
  for (final m in full.computeMetrics()) {
    out.addPath(m.extractPath(0, m.length * t), Offset.zero);
  }
  return out;
}

// ───────────────────────── hero sparkline ─────────────────────────

class Sparkline extends StatelessWidget {
  const Sparkline({super.key, required this.analytics});
  final Analytics analytics;

  @override
  Widget build(BuildContext context) {
    final totals = analytics.daily.map((d) => d.total).toList();
    return SeenAnimation(
      duration: const Duration(milliseconds: 1600),
      builder: (context, v) => SizedBox(
        height: 60,
        width: double.infinity,
        child: CustomPaint(painter: _SparkPainter(totals, v)),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.daily, this.v);
  final List<double> daily;
  final double v; // 0..1 over 1.6 s

  @override
  void paint(Canvas canvas, Size size) {
    var c = 0.0;
    final cum = daily.map((d) => c += d).toList();
    final max = cum.isEmpty || cum.last == 0 ? 1.0 : cum.last;
    final n = cum.length;
    final pts = [
      for (var i = 0; i < n; i++) Offset(i / (n - 1 == 0 ? 1 : n - 1) * size.width, size.height - 4 - (cum[i] / max) * (size.height - 10)),
    ];
    if (pts.length < 2) return;
    final line = _smooth(pts);
    // the area fades in after 0.6 s over 1 s (`.fadein`), the line draws over 1.6 s (`.draw`)
    final areaT = Curves.ease.transform(((v * 1600 - 600) / 1000).clamp(0.0, 1.0));
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0.22 * areaT), Colors.white.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      _partial(line, kEase.transform(v)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) => old.v != v || old.daily != daily;
}

// ───────────────────────── split / segmented bars ─────────────────────────

/// Row of bars separated by 3 px gaps whose widths grow from 0 when scrolled into view.
class _GrowingSegments extends StatelessWidget {
  const _GrowingSegments({required this.shares, required this.colors, required this.height, required this.delayMs, required this.durationMs});
  final List<double> shares; // each 0..1, summing to ~1
  final List<Color> colors;
  final double height;
  final int delayMs;
  final int durationMs;

  @override
  Widget build(BuildContext context) {
    return SeenAnimation(
      duration: Duration(milliseconds: delayMs + durationMs),
      builder: (context, v) {
        final t = kEase.transform(((v * (delayMs + durationMs) - delayMs) / durationMs).clamp(0.0, 1.0));
        return SizedBox(
          height: height,
          width: double.infinity,
          child: LayoutBuilder(
            builder: (context, cons) {
              final w = cons.maxWidth.isFinite ? cons.maxWidth : 300.0;
              final n = shares.length;
              final avail = w - 3.0 * (n - 1);
              return Row(
                children: [
                  for (var i = 0; i < n; i++) ...[
                    if (i > 0) const SizedBox(width: 3),
                    Container(width: math.max(0.0, avail * shares[i] * t), height: height, decoration: BoxDecoration(color: colors[i], borderRadius: BorderRadius.circular(99))),
                  ],
                ],
              );
            },
          ),
        );
      },
    );
  }
}

/// The hero's fixed / flexible split (grows after 0.3 s over 1.1 s).
class SplitBar extends StatelessWidget {
  const SplitBar({super.key, required this.fixed, required this.flex});
  final double fixed;
  final double flex;

  @override
  Widget build(BuildContext context) {
    final total = fixed + flex;
    if (total <= 0) return const SizedBox(height: 6);
    final shares = <double>[];
    final colors = <Color>[];
    if (fixed > 0) {
      shares.add(fixed / total);
      colors.add(Colors.white.withValues(alpha: 0.32));
    }
    if (flex > 0) {
      shares.add(flex / total);
      colors.add(AppColors.green2);
    }
    return _GrowingSegments(shares: shares, colors: colors, height: 6, delayMs: 300, durationMs: 1100);
  }
}

/// The category bar (grows over 1 s).
class SegmentBar extends StatelessWidget {
  const SegmentBar({super.key, required this.items});
  final List<({Color color, double value})> items;

  @override
  Widget build(BuildContext context) {
    final total = items.fold<double>(0, (s, e) => s + e.value);
    if (total <= 0) return const SizedBox(height: 8);
    return _GrowingSegments(shares: [for (final e in items) e.value / total], colors: [for (final e in items) e.color], height: 8, delayMs: 0, durationMs: 1000);
  }
}

// ───────────────────────── day-by-day chart ─────────────────────────

class DailyChart extends StatefulWidget {
  const DailyChart({super.key, required this.analytics, required this.cumulative, required this.money});
  final Analytics analytics;
  final bool cumulative;
  final String Function(num) money;

  @override
  State<DailyChart> createState() => _DailyChartState();
}

class _DailyChartState extends State<DailyChart> {
  static const double _w = 340, _h = 170, _pl = 6, _pr = 6;
  late int _sel = _defaultSel();

  List<DayStat> get _days => widget.analytics.daily;

  List<double> get _cum {
    var c = 0.0;
    return _days.map((d) => c += d.flex).toList();
  }

  int _defaultSel() {
    final days = widget.analytics.daily;
    if (widget.cumulative) return days.length - 1;
    var best = 0;
    for (var i = 1; i < days.length; i++) {
      if (days[i].flex > days[best].flex) best = i;
    }
    return best;
  }

  @override
  void didUpdateWidget(covariant DailyChart old) {
    super.didUpdateWidget(old);
    if (old.cumulative != widget.cumulative || old.analytics != widget.analytics) _sel = _defaultSel();
  }

  void _pick(double dx, double width) {
    final n = _days.length;
    final bw = (_w - _pl - _pr) / n;
    final px = dx / width * _w;
    final i = ((px - _pl) / bw).floor().clamp(0, n - 1);
    if (i != _sel) {
      HapticFeedback.selectionClick();
      setState(() => _sel = i);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = _days.length;
    final sel = _sel.clamp(0, n - 1);
    final cum = _cum;
    final d = _days[sel];
    final value = widget.cumulative ? cum[sel] : d.flex;
    final caption = '${dayLabel(d.date)} · ${d.count} purchase${d.count == 1 ? '' : 's'}'
        '${widget.cumulative ? ' · running total' : ''}${d.count == 0 ? ' · no-spend day' : ''}';
    // bars: 0.8 s each, staggered 14 ms apart; cumulative line: 1.6 s
    final totalMs = widget.cumulative ? 1600 : 800 + n * 14;
    final avg = widget.analytics.flexTotal / n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Readout(value: widget.money(value), caption: caption),
        LayoutBuilder(
          builder: (context, cons) {
            final width = cons.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (e) => _pick(e.localPosition.dx, width),
              onHorizontalDragStart: (e) => _pick(e.localPosition.dx, width),
              onHorizontalDragUpdate: (e) => _pick(e.localPosition.dx, width),
              child: SeenAnimation(
                duration: Duration(milliseconds: totalMs),
                restart: widget.cumulative,
                builder: (context, v) => CustomPaint(
                  size: Size(width, width * _h / _w),
                  painter: _DailyPainter(
                    days: _days,
                    cumulative: widget.cumulative,
                    cum: cum,
                    ms: v * totalMs,
                    selected: sel,
                    avg: avg,
                    avgLabel: 'avg ${widget.money(avg)}',
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _DailyPainter extends CustomPainter {
  _DailyPainter({required this.days, required this.cumulative, required this.cum, required this.ms, required this.selected, required this.avg, required this.avgLabel});
  final List<DayStat> days;
  final bool cumulative;
  final List<double> cum;
  final double ms; // elapsed animation time
  final int selected;
  final double avg;
  final String avgLabel;

  @override
  void paint(Canvas canvas, Size size) {
    const W = 340.0, H = 170.0, pl = 6.0, pr = 6.0, pt = 10.0, pb = 22.0;
    canvas.scale(size.width / W);
    final n = days.length;
    final vals = cumulative ? cum : days.map((d) => d.flex).toList();
    final maxV = (vals.fold<double>(0, math.max)) * 1.08;
    final mx = maxV == 0 ? 1.0 : maxV;
    final bw = (W - pl - pr) / n;
    double x(int i) => pl + i * bw;
    double y(double v) => pt + (H - pt - pb) * (1 - v / mx);

    canvas.drawLine(const Offset(pl, H - pb), const Offset(W - pr, H - pb), Paint()..color = const Color(0xFFE4E4E7));

    if (!cumulative) {
      for (var i = 0; i < n; i++) {
        final d = days[i];
        if (d.flex > 0) {
          // each bar grows from the baseline (scaleY 0 → 1 over 0.8 s, 14 ms apart)
          final p = kEase.transform(((ms - i * 14) / 800).clamp(0.0, 1.0));
          final full = math.max(0.0, H - pb - y(d.flex));
          final h = full * p;
          canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(x(i) + 1, H - pb - h, math.max(2, bw - 2.5), h), Radius.circular(math.min(4, bw / 2.4))),
            Paint()..color = i == selected ? AppColors.green : AppColors.ink,
          );
        }
        if (d.count == 0) {
          canvas.drawCircle(Offset(x(i) + bw / 2, H - pb - 3), 2.5, Paint()..color = AppColors.green);
        }
      }
      // dashed average line
      final ay = y(avg);
      final dash = Paint()
        ..color = AppColors.orange
        ..strokeWidth = 1.2;
      for (var dx = pl; dx < W - pr; dx += 8) {
        canvas.drawLine(Offset(dx, ay), Offset(math.min(dx + 4, W - pr), ay), dash);
      }
      _text(canvas, avgLabel, Offset(W - pr, ay - 2), align: TextAlign.right, color: const Color(0xFFB45309), weight: FontWeight.w500);
    } else {
      final pts = [for (var i = 0; i < n; i++) Offset(x(i) + bw / 2, y(cum[i]))];
      final line = _smooth(pts);
      final areaT = Curves.ease.transform(((ms - 600) / 1000).clamp(0.0, 1.0));
      final area = Path.from(line)
        ..lineTo(pts.last.dx, H - pb)
        ..lineTo(pts.first.dx, H - pb)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.ink.withValues(alpha: 0.16 * areaT), AppColors.ink.withValues(alpha: 0)],
          ).createShader(Rect.fromLTWH(0, pt, W, H - pt - pb)),
      );
      canvas.drawPath(
        _partial(line, kEase.transform((ms / 1600).clamp(0.0, 1.0))),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = AppColors.ink,
      );
    }

    for (final i in [0, 7, 14, 21, 28]) {
      if (i < n) _text(canvas, shortDay(days[i].date), Offset(x(i) + bw / 2, H - 2), size: 10, weight: FontWeight.w500);
    }
    // scrub cursor
    final cx = x(selected) + bw / 2;
    canvas.drawLine(Offset(cx, pt), Offset(cx, H - pb), Paint()..color = AppColors.ink.withValues(alpha: 0.3));
  }

  @override
  bool shouldRepaint(covariant _DailyPainter old) => old.ms != ms || old.selected != selected || old.cumulative != cumulative || old.days != days;
}

// ───────────────────────── 24-hour spending clock ─────────────────────────

class SpendingClock extends StatefulWidget {
  const SpendingClock({super.key, required this.analytics, required this.money});
  final Analytics analytics;
  final String Function(num) money;

  @override
  State<SpendingClock> createState() => _SpendingClockState();
}

class _SpendingClockState extends State<SpendingClock> {
  late int _hour = widget.analytics.highlights.peakHour;

  void _pick(Offset p, double size) {
    final x = p.dx - size / 2, y = p.dy - size / 2;
    var ang = math.atan2(y, x) + math.pi / 2;
    if (ang < 0) ang += math.pi * 2;
    final hr = (ang / (math.pi * 2) * 24 + 0.5).floor() % 24;
    if (hr != _hour) {
      HapticFeedback.selectionClick();
      setState(() => _hour = hr);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.analytics;
    return Center(
      child: LayoutBuilder(
        builder: (context, cons) {
          final size = math.min(cons.maxWidth, 300.0);
          final v = a.hourTotals[_hour];
          final n = a.hourCounts[_hour];
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _pick(d.localPosition, size),
            onPanUpdate: (d) => _pick(d.localPosition, size),
            child: SizedBox(
              width: size,
              height: size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SeenAnimation(
                    threshold: 0.3,
                    duration: const Duration(milliseconds: 1750),
                    builder: (context, t) => CustomPaint(
                      size: Size.square(size),
                      painter: _ClockPainter(a.hourTotals, a.highlights.peakHour, _hour, t),
                    ),
                  ),
                  IgnorePointer(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(hourLabel(_hour), style: serif(34, height: 1.0)),
                        const SizedBox(height: 3),
                        Text('${widget.money(v)} · $n buy${n == 1 ? '' : 's'}', style: sans(11, color: AppColors.mute)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ClockPainter extends CustomPainter {
  _ClockPainter(this.hours, this.peak, this.selected, this.t);
  final List<double> hours;
  final int peak;
  final int selected;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    const S = 300.0, r0 = 58.0, rmax = 92.0;
    canvas.scale(size.width / S);
    const cx = S / 2, cy = S / 2;
    Offset pol(double r, double ang) => Offset(cx + r * math.cos(ang), cy + r * math.sin(ang));
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFFE4E4E7);
    for (final r in [r0, r0 + 17, r0 + 34]) {
      canvas.drawCircle(const Offset(cx, cy), r, ring);
    }
    final mx = hours.fold<double>(0, math.max);
    final max = mx == 0 ? 1.0 : mx;
    const totalMs = 900.0 + 24 * 35;
    for (var hr = 0; hr < 24; hr++) {
      final ang = hr / 24 * math.pi * 2 - math.pi / 2;
      final v = hours[hr];
      final len = v > 0 ? 5 + (v / max) * (rmax - r0 - 5 + 22) : 2.0;
      final p = ((t * totalMs - hr * 35) / 900).clamp(0.0, 1.0);
      final e = Curves.easeOutCubic.transform(p);
      Color col;
      if (v > 0) {
        col = hr == peak ? AppColors.green : AppColors.ink.withValues(alpha: 0.25 + (v / max) * 0.75);
      } else {
        col = const Color(0xFFDCDCE0);
      }
      col = col.withValues(alpha: (col.a) * (hr == selected ? 1 : 0.55));
      canvas.drawLine(
        pol(r0, ang),
        pol(r0 + len * e, ang),
        Paint()
          ..color = col
          ..strokeWidth = 9
          ..strokeCap = StrokeCap.round,
      );
    }
    for (final e in const [(0, '12A'), (6, '6A'), (12, '12P'), (18, '6P')]) {
      final p = pol(rmax + 40, e.$1 / 24 * math.pi * 2 - math.pi / 2);
      _text(canvas, e.$2, Offset(p.dx, p.dy + 8), size: 11);
    }
  }

  @override
  bool shouldRepaint(covariant _ClockPainter old) => old.t != t || old.selected != selected || old.hours != hours;
}

// ───────────────────────── week × hour heatmap ─────────────────────────

class Heatmap extends StatefulWidget {
  const Heatmap({super.key, required this.analytics, required this.money});
  final Analytics analytics;
  final String Function(num) money;

  @override
  State<Heatmap> createState() => _HeatmapState();
}

class _HeatmapState extends State<Heatmap> {
  late ({int d, int h, double v}) _best = _computeBest();
  late ({int d, int h, double v}) _sel = _best;

  ({int d, int h, double v}) _computeBest() {
    var b = (d: 0, h: 0, v: 0.0);
    final hm = widget.analytics.heatmap;
    for (var d = 0; d < hm.length; d++) {
      for (var h = 0; h < hm[d].length; h++) {
        if (hm[d][h] > b.v) b = (d: d, h: h, v: hm[d][h]);
      }
    }
    return b;
  }

  // cells pop in (scale .4 → 1, fade) 14 ms apart, 0.5 s each
  static const double _cellMs = 500;
  static const double _maxDelay = (6 + 11) * 14.0;

  @override
  Widget build(BuildContext context) {
    final hm = widget.analytics.heatmap;
    final hmax = hm.expand((r) => r).fold<double>(0, math.max);
    final mx = hmax == 0 ? 1.0 : hmax;
    final isBest = _sel.d == _best.d && _sel.h == _best.h;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Readout(
          value: widget.money(_sel.v),
          caption: '${isBest ? 'Hottest slot: ' : ''}${kDaysLong[_sel.d]}s around ${hourLabel(_sel.h)}',
        ),
        SeenAnimation(
          duration: const Duration(milliseconds: 500 + 238),
          builder: (context, v) {
            final ms = v * (_cellMs + _maxDelay);
            return LayoutBuilder(
              builder: (context, cons) {
                const label = 28.0, gap = 2.0;
                final cell = (cons.maxWidth - label - gap * 24) / 24;
                return Column(
                  children: [
                    for (var d = 0; d < 7; d++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: gap),
                        child: Row(
                          children: [
                            SizedBox(width: label, child: Text(kDays[d], style: sans(10, color: AppColors.mute))),
                            for (var h = 0; h < 24; h++) ...[
                              if (h > 0) const SizedBox(width: gap),
                              _cell(d, h, hm[d][h], mx, cell, ms),
                            ],
                          ],
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(top: 4, left: label),
                      child: Row(
                        children: [
                          for (final s in ['12a', '6a', '12p', '6p']) Expanded(child: Text(s, style: sans(10, color: AppColors.mute))),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _cell(int d, int h, double value, double mx, double size, double ms) {
    final p = kEase.transform(((ms - (d + h ~/ 2) * 14) / _cellMs).clamp(0.0, 1.0));
    final selected = _sel.d == d && _sel.h == h;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _sel = (d: d, h: h, v: value));
      },
      child: Opacity(
        opacity: p,
        child: Transform.scale(
          scale: 0.4 + 0.6 * p,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: value > 0 ? AppColors.ink.withValues(alpha: 0.07 + math.sqrt(value / mx) * 0.93) : AppColors.soft,
              borderRadius: BorderRadius.circular(3),
              border: selected ? Border.all(color: AppColors.green, width: 2) : null,
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── weekday bars ─────────────────────────

class WeekdayBars extends StatelessWidget {
  const WeekdayBars({super.key, required this.totals});
  final List<double> totals;

  @override
  Widget build(BuildContext context) {
    final mx = totals.fold<double>(0, math.max);
    final max = mx == 0 ? 1.0 : mx;
    return InView(
      builder: (context, seen) => SizedBox(
        height: 140,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var k = 0; k < totals.length; k++)
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(kfmt(totals[k]), style: sans(10, color: totals[k] == mx ? AppColors.ink : AppColors.mute, weight: totals[k] == mx ? FontWeight.w700 : FontWeight.w400)),
                    const SizedBox(height: 4),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: seen ? totals[k] / max * 86 : 0),
                      duration: Duration(milliseconds: 800 + k * 60),
                      curve: kEase,
                      builder: (context, h, _) => Container(
                        width: 34,
                        height: math.max(2, h),
                        decoration: BoxDecoration(color: totals[k] == mx ? AppColors.ink : const Color(0xFFD9D9DD), borderRadius: BorderRadius.circular(9)),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(kDays[k], style: sans(10, color: totals[k] == mx ? AppColors.ink : AppColors.mute, weight: totals[k] == mx ? FontWeight.w700 : FontWeight.w400)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
