import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// The original UI's easing curve: cubic-bezier(.2,.8,.2,1).
const Curve kEase = Cubic(0.2, 0.8, 0.2, 1);

/// 1 - 2^(-10x): the count-up easing used by the original UI.
class ExpoOut extends Curve {
  const ExpoOut();
  @override
  double transformInternal(double t) => t >= 1 ? 1 : 1 - math.pow(2, -10 * t).toDouble();
}

/// Tells descendants whether their tab is the visible one, so "reveal on scroll" animations
/// do not run while a tab is hidden inside the IndexedStack.
class TabScope extends InheritedWidget {
  const TabScope({super.key, required this.active, required super.child});
  final bool active;

  static bool isActive(BuildContext context) => context.dependOnInheritedWidgetOfExactType<TabScope>()?.active ?? true;

  @override
  bool updateShouldNotify(TabScope old) => old.active != active;
}

/// Runs the tab-switch animation (fade + 12px rise, 0.45 s) every time the tab becomes visible.
class TabEnter extends StatefulWidget {
  const TabEnter({super.key, required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  State<TabEnter> createState() => _TabEnterState();
}

class _TabEnterState extends State<TabEnter> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 450), value: widget.active ? 0 : 1);

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.forward(from: 0);
  }

  @override
  void didUpdateWidget(covariant TabEnter old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TabScope(
      active: widget.active,
      child: AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final t = kEase.transform(_c.value);
          return Opacity(opacity: t, child: Transform.translate(offset: Offset(0, (1 - t) * 12), child: child));
        },
      ),
    );
  }
}

/// Calls [builder] with `seen == true` (and keeps it true) once at least [threshold] of this widget
/// is inside the nearest vertical scrollable, like the original IntersectionObserver (threshold 0.12).
/// Outside a scrollable it is "seen" right after the first frame.
class InView extends StatefulWidget {
  const InView({super.key, required this.builder, this.threshold = 0.12});
  final Widget Function(BuildContext context, bool seen) builder;
  final double threshold;

  @override
  State<InView> createState() => _InViewState();
}

class _InViewState extends State<InView> {
  bool _seen = false;
  bool _active = true;
  ScrollPosition? _pos;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _active = TabScope.isActive(context);
    final p = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (p != _pos) {
      _pos?.removeListener(_schedule);
      _pos = p;
      _pos?.addListener(_schedule);
    }
    _schedule();
  }

  @override
  void dispose() {
    _pos?.removeListener(_schedule);
    super.dispose();
  }

  bool _pending = false;

  // Always check after the frame, never in the middle of layout/scroll notifications.
  void _schedule() {
    if (_seen || _pending) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      _check();
    });
  }

  void _mark() {
    _seen = true;
    _pos?.removeListener(_schedule);
    if (mounted) setState(() {});
  }

  void _check() {
    if (!mounted || _seen || !_active) return;
    final ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) return;
    final scrollable = Scrollable.maybeOf(context, axis: Axis.vertical);
    if (scrollable == null) {
      _mark();
      return;
    }
    final vp = scrollable.context.findRenderObject();
    if (vp is! RenderBox || !vp.attached || !vp.hasSize) return;
    final top = ro.localToGlobal(Offset.zero, ancestor: vp).dy;
    final h = ro.size.height;
    final vh = vp.size.height;
    final visible = math.min(top + h, vh) - math.max(top, 0.0);
    if (visible <= 0) return;
    if (visible >= h * widget.threshold || visible >= vh * 0.5) _mark();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _seen);
}

/// An animation (0 → 1 over [duration]) that starts the first time the widget scrolls into view.
/// Change [restart] to replay it (e.g. when a chart switches mode).
class SeenAnimation extends StatefulWidget {
  const SeenAnimation({super.key, required this.duration, required this.builder, this.threshold = 0.12, this.restart});
  final Duration duration;
  final Widget Function(BuildContext context, double value) builder;
  final double threshold;
  final Object? restart;

  @override
  State<SeenAnimation> createState() => _SeenAnimationState();
}

class _SeenAnimationState extends State<SeenAnimation> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);
  bool _started = false;

  @override
  void didUpdateWidget(covariant SeenAnimation old) {
    super.didUpdateWidget(old);
    _c.duration = widget.duration;
    if (old.restart != widget.restart && _started) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InView(
      threshold: widget.threshold,
      builder: (context, seen) {
        if (seen && !_started) {
          _started = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _c.forward(from: 0);
          });
        }
        return AnimatedBuilder(animation: _c, builder: (context, _) => widget.builder(context, _c.value));
      },
    );
  }
}

/// Fades + rises into place when it scrolls into view. Stagger with [index] (60 ms each), like `.rv`.
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.index = 0, this.delayMs, this.offset = 16, this.durationMs = 550});
  final Widget child;
  final int index;
  final int? delayMs;
  final double offset;
  final int durationMs;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return InView(
      builder: (context, seen) => _RevealBox(
        seen: seen,
        delayMs: widget.delayMs ?? 60 * widget.index,
        offset: widget.offset,
        durationMs: widget.durationMs,
        child: widget.child,
      ),
    );
  }
}

class _RevealBox extends StatefulWidget {
  const _RevealBox({required this.seen, required this.delayMs, required this.offset, required this.durationMs, required this.child});
  final bool seen;
  final int delayMs;
  final double offset;
  final int durationMs;
  final Widget child;

  @override
  State<_RevealBox> createState() => _RevealBoxState();
}

class _RevealBoxState extends State<_RevealBox> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: widget.durationMs));
  Timer? _t;

  @override
  void initState() {
    super.initState();
    if (widget.seen) _start();
  }

  @override
  void didUpdateWidget(covariant _RevealBox old) {
    super.didUpdateWidget(old);
    if (widget.seen && !old.seen) _start();
  }

  void _start() {
    if (widget.delayMs <= 0) {
      _c.forward();
    } else {
      _t = Timer(Duration(milliseconds: widget.delayMs), () {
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
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = kEase.transform(_c.value);
        return Opacity(opacity: t, child: Transform.translate(offset: Offset(0, (1 - t) * widget.offset), child: child));
      },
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
      Text(text.toUpperCase(), style: sans(11, color: color, weight: FontWeight.w600, letterSpacing: 0.9, height: 1.2));
}

class PageTitle extends StatelessWidget {
  const PageTitle({super.key, required this.title, this.italic, this.sub});
  final String title;
  final String? italic;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4, 6, 4, sub == null ? 4 : 18),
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

/// Number that counts up from zero when it scrolls into view (same easing as the original).
class CountUpText extends StatelessWidget {
  const CountUpText({super.key, required this.value, required this.style, required this.format, this.durationMs = 1400});
  final double value;
  final TextStyle style;
  final String Function(double) format;
  final int durationMs;

  @override
  Widget build(BuildContext context) {
    return InView(
      builder: (context, seen) => TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: seen ? value : 0),
        duration: Duration(milliseconds: durationMs),
        curve: const ExpoOut(),
        builder: (context, v, _) => Text(format(v), style: style),
      ),
    );
  }
}

/// A horizontal bar that expands to [fraction] of its parent's width when it scrolls into view.
class GrowBar extends StatelessWidget {
  const GrowBar({super.key, required this.fraction, required this.color, this.height = 4, this.delayMs = 0});
  final double fraction;
  final Color color;
  final double height;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    return InView(builder: (context, seen) => _GrowBarBody(seen: seen, fraction: fraction, color: color, height: height, delayMs: delayMs));
  }
}

class _GrowBarBody extends StatefulWidget {
  const _GrowBarBody({required this.seen, required this.fraction, required this.color, required this.height, required this.delayMs});
  final bool seen;
  final double fraction;
  final Color color;
  final double height;
  final int delayMs;

  @override
  State<_GrowBarBody> createState() => _GrowBarBodyState();
}

class _GrowBarBodyState extends State<_GrowBarBody> {
  bool _go = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    if (widget.seen) _arm();
  }

  @override
  void didUpdateWidget(covariant _GrowBarBody old) {
    super.didUpdateWidget(old);
    if (widget.seen && !old.seen) _arm();
  }

  void _arm() {
    _t = Timer(Duration(milliseconds: 40 + widget.delayMs), () {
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
      width: double.infinity,
      child: AnimatedFractionallySizedBox(
        duration: const Duration(milliseconds: 1000),
        curve: kEase,
        alignment: Alignment.centerLeft,
        widthFactor: _go ? f : 0,
        heightFactor: 1,
        child: DecoratedBox(decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(99))),
      ),
    );
  }
}

/// A full-width grey track with the coloured fill growing from the LEFT edge.
class TrackBar extends StatelessWidget {
  const TrackBar({super.key, required this.fraction, required this.color, this.height = 4, this.delayMs = 0, this.track = AppColors.track});
  final double fraction;
  final Color color;
  final double height;
  final int delayMs;
  final Color track;

  @override
  Widget build(BuildContext context) {
    // The explicit full width matters: inside a centred Column the track used to shrink to the fill's
    // width and sit in the middle of the row.
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: ColoredBox(
          color: track,
          child: Align(
            alignment: Alignment.centerLeft,
            child: GrowBar(fraction: fraction, color: color, height: height, delayMs: delayMs),
          ),
        ),
      ),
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

/// The big value readout used above interactive charts (value on top, caption below).
class Readout extends StatelessWidget {
  const Readout({super.key, required this.value, required this.caption});
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      margin: const EdgeInsets.only(bottom: 6),
      alignment: Alignment.topLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: serif(32, letterSpacing: -0.6, height: 1.1)),
          Text(caption, style: sans(12, color: AppColors.mute, height: 1.3)),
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
