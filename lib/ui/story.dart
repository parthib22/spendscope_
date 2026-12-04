import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/analytics.dart';
import '../data/gemini.dart' show Insights;
import '../state/app_state.dart';
import 'format.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> openStory(BuildContext context) {
  HapticFeedback.mediumImpact();
  return Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: true,
    transitionDuration: const Duration(milliseconds: 350),
    reverseTransitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (_, __, ___) => const StoryScreen(),
    transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
  ));
}

class _Slide {
  const _Slide({required this.bg, required this.dark, required this.builder});
  final Color bg;
  final bool dark; // dark ink on a light background
  final Widget Function(AppState s) builder;
}

const int _slideMs = 5200;

class StoryScreen extends StatefulWidget {
  const StoryScreen({super.key});

  @override
  State<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends State<StoryScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: _slideMs));
  int _i = 0;
  List<_Slide>? _slides;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((st) {
      if (st == AnimationStatus.completed) _go(_i + 1);
    });
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _go(int i) {
    final n = _slides?.length ?? 0;
    if (i < 0) i = 0;
    if (n > 0 && i >= n) {
      Navigator.of(context).maybePop();
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _i = i);
    _c.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    _slides = _buildSlides(s);
    final slide = _slides![_i.clamp(0, _slides!.length - 1)];
    final ink = slide.dark ? Colors.black : Colors.white;
    final top = MediaQuery.of(context).padding.top;
    final bottom = MediaQuery.of(context).padding.bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: slide.dark ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: slide.bg,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPressStart: (_) => _c.stop(),
          onLongPressEnd: (_) => _c.forward(),
          onTapUp: (d) {
            final x = d.globalPosition.dx / MediaQuery.of(context).size.width;
            _go(x < 0.3 ? _i - 1 : _i + 1);
          },
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 450),
                  child: Container(
                    key: ValueKey(_i),
                    color: slide.bg,
                    padding: EdgeInsets.fromLTRB(28, top + 40, 28, bottom + 28),
                    alignment: Alignment.centerLeft,
                    child: DefaultTextStyle(
                      style: sans(19, color: ink, weight: FontWeight.w500, height: 1.45),
                      child: slide.builder(s),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                top: top + 8,
                child: Row(
                  children: [
                    for (var k = 0; k < _slides!.length; k++)
                      Expanded(
                        child: Container(
                          height: 3,
                          margin: EdgeInsets.only(right: k == _slides!.length - 1 ? 0 : 5),
                          decoration: BoxDecoration(color: (slide.dark ? Colors.black : Colors.white).withValues(alpha: slide.dark ? 0.18 : 0.28), borderRadius: BorderRadius.circular(9)),
                          child: k < _i
                              ? Container(decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(9)))
                              : k == _i
                                  ? AnimatedBuilder(
                                      animation: _c,
                                      builder: (context, _) => FractionallySizedBox(
                                        alignment: Alignment.centerLeft,
                                        widthFactor: _c.value,
                                        child: Container(decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(9))),
                                      ),
                                    )
                                  : null,
                        ),
                      ),
                  ],
                ),
              ),
              Positioned(
                right: 14,
                top: top + 18,
                child: GestureDetector(
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: const Color(0x40808080), shape: BoxShape.circle),
                    child: Icon(Icons.close_rounded, size: 18, color: ink),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── slides ─────────────────────────

Widget _kicker(String t) => Reveal(delayMs: 100, offset: 30, child: Opacity(opacity: 0.65, child: Text(t.toUpperCase(), style: sans(12, weight: FontWeight.w600, letterSpacing: 1.6, color: null))));

Widget _huge(String t, double size, {double ls = -3, Widget? override}) => Reveal(
      delayMs: 250,
      offset: 30,
      durationMs: 800,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: override ?? Text(t, style: serif(size, letterSpacing: ls, height: 0.92, color: null)),
      ),
    );

Widget _line(List<InlineSpan> spans) => Reveal(
      delayMs: 500,
      offset: 30,
      durationMs: 800,
      child: Padding(
        padding: const EdgeInsets.only(right: 24),
        child: Text.rich(TextSpan(children: spans)),
      ),
    );

TextSpan _t(String s) => TextSpan(text: s);
TextSpan _b(String s) => TextSpan(text: s, style: const TextStyle(fontWeight: FontWeight.w700));

Widget _circle(Widget child) => Reveal(
      delayMs: 200,
      offset: 20,
      durationMs: 900,
      child: Container(
        width: 84,
        height: 84,
        alignment: Alignment.center,
        margin: const EdgeInsets.only(bottom: 6),
        decoration: const BoxDecoration(color: Color(0x2E7F7F7F), shape: BoxShape.circle),
        child: child,
      ),
    );

List<_Slide> _buildSlides(AppState s) {
  final a = s.a!;
  final h = a.highlights;
  final I = s.insights;
  final money = s.money;
  final flexCats = a.categories.where((c) => c.name != 'Rent').toList();
  final top = flexCats.isNotEmpty ? flexCats.first : a.categories.first;
  final merchants = a.merchants.where((m) => m.category != 'Rent').toList();
  final topM = merchants.isNotEmpty ? merchants.first : a.merchants.first;
  final month = monthOf(a.period.start);
  final slides = <_Slide>[];

  slides.add(_Slide(
    bg: AppColors.ink,
    dark: false,
    builder: (_) => Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
      _kicker('Your month in money'),
      _huge('${month.month}\n${month.year}', 84),
      _line([_t("${a.count} purchases. ${a.period.days} days. Let's look at where it all went →")]),
    ]),
  ));

  slides.add(_Slide(
    bg: const Color(0xFFF1F1F2),
    dark: true,
    builder: (_) => Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
      _kicker('You spent'),
      _huge('', 0, override: CountUpText(value: a.total, format: (v) => money(v), durationMs: 1600, style: serif(76, letterSpacing: -3, height: 0.92, color: Colors.black))),
      _line([_t("That's "), _b(money(a.avgPerDay)), _t(' a day. Of it, '), _b(money(a.fixedTotal)), _t(' was rent — the other '), _b(money(a.flexTotal)), _t(' was up to you.')]),
    ]),
  ));

  slides.add(_Slide(
    bg: const Color(0xFF15803D),
    dark: false,
    builder: (_) => Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
      _kicker('Your #1 category'),
      _circle(Icon(iconOf(top.name), size: 38, color: Colors.white)),
      _huge(top.name, 56, ls: -2),
      _line([_b(money(top.total)), _t(' across ${top.count} purchases — '), _b(pct(a.flexTotal == 0 ? 0 : top.total / a.flexTotal)), _t(' of your flexible spending.')]),
    ]),
  ));

  final mm = flexCats.take(4).toList();
  final mmax = mm.isEmpty ? 1.0 : mm.first.total;
  slides.add(_Slide(
    bg: AppColors.ink,
    dark: false,
    builder: (_) => Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
      _kicker('The podium'),
      const SizedBox(height: 16),
      Reveal(delayMs: 250, offset: 30, child: Text('Top merchant: ${topM.name}\n${money(topM.total)} · ${topM.count} orders', style: sans(24, weight: FontWeight.w800, height: 1.35, color: null))),
      const SizedBox(height: 26),
      Reveal(
        delayMs: 700,
        offset: 30,
        child: Column(
          children: [
            for (final c in mm)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Icon(iconOf(c.name), size: 20, color: Colors.white),
                    const SizedBox(width: 10),
                    Container(width: math.max(12, c.total / mmax * 70), height: 8, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(9))),
                    const SizedBox(width: 10),
                    Flexible(child: Text('${c.name} · ${money(c.total)}', style: sans(15, weight: FontWeight.w500, color: Colors.white), overflow: TextOverflow.ellipsis)),
                  ],
                ),
              ),
          ],
        ),
      ),
    ]),
  ));

  slides.add(_Slide(
    bg: const Color(0xFFF5B53D),
    dark: true,
    builder: (_) => Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
      _kicker('Rush hour'),
      _circle(Icon(h.peakHour >= 5 && h.peakHour < 17 ? Icons.wb_sunny_outlined : Icons.nightlight_outlined, size: 38, color: Colors.black)),
      _huge(hourLabel(h.peakHour), 84),
      _line([_t('is when your wallet opens most. And '), _b('${h.lateNightCount}'), _t(' times it opened after midnight — '), _b(money(h.lateNightTotal)), _t('.')]),
    ]),
  ));

  slides.add(_Slide(
    bg: const Color(0xFFF1F1F2),
    dark: true,
    builder: (_) => Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
      _kicker('Biggest day'),
      _huge(shortDay(h.busiestDay), 66),
      _line([
        _b(money(h.busiestDayTotal)),
        _t(' in a single day (excluding rent). '),
        if (h.noSpendDays > 0) ...[_t('You also had '), _b('${h.noSpendDays}'), _t(' no-spend day${h.noSpendDays > 1 ? 's' : ''} 🎉')],
      ]),
    ]),
  ));

  slides.add(_Slide(bg: AppColors.ink, dark: false, builder: (_) => _aiSlide(I, money)));
  return slides;
}

Widget _aiSlide(Insights? I, String Function(num) money) {
  if (I != null && I.archetype.title.isNotEmpty) {
    final sc = I.healthScore.round();
    return Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
      _kicker('Gemini says you are'),
      _circle(Text(I.archetype.emoji.isEmpty ? '🧠' : I.archetype.emoji, style: const TextStyle(fontSize: 44))),
      _huge(I.archetype.title, 48, ls: -1.5),
      _line([_t(I.archetype.description)]),
      if (sc > 0)
        Reveal(
          delayMs: 700,
          offset: 30,
          child: Padding(
            padding: const EdgeInsets.only(top: 26),
            child: Row(children: [
              const Text('Habits score  '),
              CountUpText(value: sc.toDouble(), format: (v) => '${v.round()}', style: sans(26, weight: FontWeight.w700, color: Colors.white)),
            ]),
          ),
        ),
    ]);
  }
  return Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
    _kicker('Next up'),
    _circle(const Icon(Icons.auto_awesome_rounded, size: 38, color: Colors.white)),
    _huge('Want the AI read?', 46, ls: -1.5),
    _line([_t('Open the Insights tab to get your spender type, habits score, savings ideas and a forecast.')]),
  ]);
}
