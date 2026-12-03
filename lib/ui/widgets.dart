import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// Fades + slides its child in shortly after it is first built (the "reveal on scroll" effect).
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.index = 0, this.delayMs, this.dy = 0.05, this.durationMs = 700});
  final Widget child;
  final int index;
  final int? delayMs;
  final double dy;
  final int durationMs;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: widget.durationMs));
  late final Animation<double> _curve = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  Timer? _t;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final ms = widget.delayMs ?? 55 * widget.index;
    if (ms <= 0) {
      _c.forward();
    } else {
      _t = Timer(Duration(milliseconds: ms), () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(
        position: Tween<Offset>(begin: Offset(0, widget.dy), end: Offset.zero).animate(_curve),
        child: widget.child,
      ),
    );
  }
}

/// Shrinks slightly while pressed.
class Tappable extends StatefulWidget {
  const Tappable({super.key, required this.child, this.onTap, this.scale = 0.96});
  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<Tappable> createState() => _TappableState();
}

class _TappableState extends State<Tappable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.color = AppColors.card, this.radius = 22, this.padding = const EdgeInsets.all(18), this.margin = const EdgeInsets.only(bottom: 12)});
  final Widget child;
  final Color color;
  final double radius;
  final EdgeInsets padding;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      width: double.infinity,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius)),
      child: child,
    );
  }
}

class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color = AppColors.mute});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: sans(11, color: color, weight: FontWeight.w600, letterSpacing: 1.1));
}

class PageTitle extends StatelessWidget {
  const PageTitle({super.key, required this.title, this.italic, this.sub});
  final String title;
  final String? italic;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4, 6, 4, sub == null ? 14 : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(text: title, style: serif(44, letterSpacing: -1)),
              if (italic != null) TextSpan(text: ' $italic', style: serif(44, letterSpacing: -1, color: AppColors.mute, style: FontStyle.italic)),
            ]),
          ),
          if (sub != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(sub!, style: sans(14, color: AppColors.mute))),
        ],
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.label, {super.key, required this.onTap, this.block = false});
  final String label;
  final VoidCallback? onTap;
  final bool block;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      onTap: onTap,
      child: Container(
        width: block ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
        decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(999)),
        child: Text(label, textAlign: TextAlign.center, style: sans(14.5, color: Colors.white, weight: FontWeight.w600)),
      ),
    );
  }
}

class GhostButton extends StatelessWidget {
  const GhostButton(this.label, {super.key, required this.onTap, this.small = false, this.color = AppColors.ink, this.background = AppColors.card});
  final String label;
  final VoidCallback? onTap;
  final bool small;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: small ? 14 : 22, vertical: small ? 9 : 12),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(999)),
        child: Text(label, style: sans(small ? 12.5 : 14, color: color, weight: FontWeight.w600)),
      ),
    );
  }
}

class CircleIconButton extends StatelessWidget {
  const CircleIconButton({super.key, required this.icon, required this.onTap, this.size = 40, this.background = AppColors.card, this.tooltip});
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final Color background;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tappable(
        scale: 0.9,
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: background, shape: BoxShape.circle),
          child: Icon(icon, size: size * 0.48, color: AppColors.ink),
        ),
      ),
    );
  }
}

/// Number that counts up from zero (or its previous value) when it appears.
class CountUpText extends StatelessWidget {
  const CountUpText({super.key, required this.value, required this.style, required this.format, this.durationMs = 1400});
  final double value;
  final TextStyle style;
  final String Function(double) format;
  final int durationMs;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value),
      duration: Duration(milliseconds: durationMs),
      curve: Curves.easeOutExpo,
      builder: (context, v, _) => Text(format(v), style: style),
    );
  }
}

/// A horizontal bar that grows to [fraction] of its parent's width.
class GrowBar extends StatefulWidget {
  const GrowBar({super.key, required this.fraction, required this.color, this.height = 4, this.delayMs = 0});
  final double fraction;
  final Color color;
  final double height;
  final int delayMs;

  @override
  State<GrowBar> createState() => _GrowBarState();
}

class _GrowBarState extends State<GrowBar> {
  bool _go = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(Duration(milliseconds: 80 + widget.delayMs), () {
      if (mounted) setState(() => _go = true);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.fraction.isNaN ? 0.0 : widget.fraction.clamp(0.0, 1.0);
    return SizedBox(
      height: widget.height,
      child: AnimatedFractionallySizedBox(
        duration: const Duration(milliseconds: 1000),
        curve: Curves.easeOutCubic,
        alignment: Alignment.centerLeft,
        widthFactor: _go ? f : 0,
        heightFactor: 1,
        child: DecoratedBox(decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(99))),
      ),
    );
  }
}

/// Track (soft background) + growing bar.
class TrackBar extends StatelessWidget {
  const TrackBar({super.key, required this.fraction, required this.color, this.height = 4, this.delayMs = 0, this.track = AppColors.soft});
  final double fraction;
  final Color color;
  final double height;
  final int delayMs;
  final Color track;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: Container(color: track, child: GrowBar(fraction: fraction, color: color, height: height, delayMs: delayMs)),
    );
  }
}

class CategoryIconBox extends StatelessWidget {
  const CategoryIconBox(this.category, {super.key, this.size = 40});
  final String category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = colorOf(category);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(size * 0.32)),
      child: Icon(iconOf(category), size: size * 0.48, color: c),
    );
  }
}

/// iOS-style switch used for "Include rent".
class MiniSwitch extends StatelessWidget {
  const MiniSwitch({super.key, required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: 36,
      height: 21,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: on ? AppColors.ink : const Color(0xFFD9D9DD), borderRadius: BorderRadius.circular(99)),
      alignment: on ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(width: 15, height: 15, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
    );
  }
}

class Chip2 extends StatelessWidget {
  const Chip2({super.key, required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(color: on ? AppColors.ink : AppColors.soft, borderRadius: BorderRadius.circular(999)),
        child: Text(label, style: sans(12.5, color: on ? Colors.white : AppColors.mute, weight: FontWeight.w600)),
      ),
    );
  }
}

/// The big money/value readout used above interactive charts.
class Readout extends StatelessWidget {
  const Readout({super.key, required this.value, required this.caption});
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 10,
        children: [
          Text(value, style: serif(30, letterSpacing: -0.5)),
          Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(caption, style: sans(12.5, color: AppColors.mute))),
        ],
      ),
    );
  }
}

/// Three rotating rings — the SpendScope logo mark.
class LogoOrb extends StatefulWidget {
  const LogoOrb({super.key, this.size = 92, this.color = AppColors.ink, this.float = true});
  final double size;
  final Color color;
  final bool float;

  @override
  State<LogoOrb> createState() => _LogoOrbState();
}

class _LogoOrbState extends State<LogoOrb> with TickerProviderStateMixin {
  // 126 s is the least common multiple of the 14 s / 9 s / 6 s ring periods, so the loop is seamless.
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 126))..repeat();
  late final AnimationController _bob = AnimationController(vsync: this, duration: const Duration(milliseconds: 2500))..repeat(reverse: true);

  @override
  void dispose() {
    _spin.dispose();
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_spin, _bob]),
      builder: (context, _) {
        final dy = widget.float ? -6 * Curves.easeInOut.transform(_bob.value) : 0.0;
        return Transform.translate(
          offset: Offset(0, dy),
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _OrbPainter(_spin.value, widget.color),
          ),
        );
      },
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.t, this.color);
  final double t; // 0..1 over 126 s
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120);
    void ring(double r, double dash, double opacity, double turns) {
      canvas.save();
      canvas.translate(60, 60);
      canvas.rotate(turns * 2 * math.pi);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: opacity);
      canvas.drawArc(Rect.fromCircle(center: Offset.zero, radius: r), 0, dash / r, false, paint);
      canvas.restore();
    }

    ring(52, 240, 1, t * 9); // 14 s period
    ring(35, 130, 0.65, -t * 14); // 9 s period, reversed
    ring(18, 60, 0.35, t * 21); // 6 s period
  }

  @override
  bool shouldRepaint(covariant _OrbPainter old) => old.t != t || old.color != color;
}

/// Dashed rounded-rectangle outline.
class DashedBorder extends StatelessWidget {
  const DashedBorder({super.key, required this.child, this.color = const Color(0xFFD2D2D6), this.radius = 26, this.strokeWidth = 1.5});
  final Widget child;
  final Color color;
  final double radius;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _DashedPainter(color, radius, strokeWidth), child: child);
  }
}

class _DashedPainter extends CustomPainter {
  _DashedPainter(this.color, this.radius, this.strokeWidth);
  final Color color;
  final double radius;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = color;
    final rrect = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width, size.height).deflate(strokeWidth / 2), Radius.circular(radius));
    final path = Path()..addRRect(rrect);
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + 7, m.length)), paint);
        d += 12;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedPainter old) => old.color != color || old.radius != radius;
}
