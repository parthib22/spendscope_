import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'format.dart';
import 'overview_tab.dart' show kTabPadding;
import 'settings_sheet.dart';
import 'theme.dart';
import 'widgets.dart';

class InsightsTab extends StatelessWidget {
  const InsightsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final a = s.a!;
    final pad = kTabPadding.copyWith(bottom: 120 + MediaQuery.of(context).padding.bottom);
    const title = PageTitle(title: 'Insights', sub: 'A Gemini read of your month');

    if (s.ai == AiStatus.loading) {
      return ListView(padding: pad, children: [title, _Thinking(count: a.count)]);
    }
    if (s.ai == AiStatus.error) {
      return ListView(
        padding: pad,
        children: [
          title,
          AppCard(
            color: const Color(0xFF3A1214),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Couldn't get insights", style: sans(15, color: Colors.white, weight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(s.aiError, style: sans(12.5, color: const Color(0xFFFFB3B3))),
                const SizedBox(height: 14),
                Row(children: [
                  PrimaryButton('Try again', onTap: () => s.generateInsights()),
                  const SizedBox(width: 8),
                  GhostButton('Settings', onTap: () => openSettingsSheet(context)),
                ]),
              ],
            ),
          ),
        ],
      );
    }
    final I = s.insights;
    if (I == null) {
      return ListView(
        padding: pad,
        children: [
          title,
          Reveal(
            child: AppCard(
              radius: 26,
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
              child: Column(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: const BoxDecoration(color: AppColors.ink, shape: BoxShape.circle),
                    child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 24),
                  ),
                  const SizedBox(height: 16),
                  Text('Let Gemini decode your spending', textAlign: TextAlign.center, style: serif(30, letterSpacing: -0.5, height: 1.05)),
                  const SizedBox(height: 10),
                  Text(
                    'Get a personality read, a habits score, savings ideas, a budget and a forecast — all from your ${a.count} transactions.',
                    textAlign: TextAlign.center,
                    style: sans(13.5, color: AppColors.mute, height: 1.45),
                  ),
                  const SizedBox(height: 18),
                  PrimaryButton(s.settings.apiKey.isNotEmpty ? 'Generate AI insights' : 'Add API key to start', block: true, onTap: () => s.generateInsights()),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final money = s.money;
    var i = 0;
    final sc = I.healthScore.clamp(0, 100).toDouble();
    final scoreColor = sc < 40 ? AppColors.red : (sc < 70 ? AppColors.orange : AppColors.green);
    final totalSave = I.savings.fold<double>(0, (t, x) => t + x.monthlySaving);
    final bmax = math.max(1.0, I.budget.fold<double>(0, (m, b) => math.max(m, math.max(b.current, b.suggested))));

    return ListView(
      padding: pad,
      children: [
        title,
        Reveal(
          index: i++,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('AI read of your month'),
                const SizedBox(height: 6),
                Text(I.headline, style: serif(32, letterSpacing: -0.6, height: 1.05)),
                const SizedBox(height: 10),
                Text(I.summary, style: sans(14, color: AppColors.mute, height: 1.5)),
              ],
            ),
          ),
        ),
        if (I.archetype.title.isNotEmpty)
          Reveal(
            index: i++,
            child: AppCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(I.archetype.emoji.isEmpty ? '🧠' : I.archetype.emoji, style: const TextStyle(fontSize: 40)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Eyebrow('Your spender type'),
                        const SizedBox(height: 4),
                        Text(I.archetype.title, style: serif(28, letterSpacing: -0.4)),
                        const SizedBox(height: 4),
                        Text(I.archetype.description, style: sans(13, color: AppColors.mute, height: 1.45)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        Reveal(
          index: i++,
          child: AppCard(
            child: Row(
              children: [
                SizedBox(
                  width: 104,
                  height: 104,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: sc / 100),
                        duration: const Duration(milliseconds: 1400),
                        curve: Curves.easeOutCubic,
                        builder: (context, v, _) => CustomPaint(size: const Size.square(104), painter: _RingPainter(v, scoreColor)),
                      ),
                      CountUpText(value: sc, format: (v) => '${v.round()}', style: serif(36, color: scoreColor)),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Eyebrow('Habits score'),
                      const SizedBox(height: 4),
                      Text(sc >= 70 ? 'Looking healthy' : (sc >= 40 ? 'Room to improve' : 'Needs attention'), style: serif(26, letterSpacing: -0.4)),
                      const SizedBox(height: 4),
                      Text(I.healthReason, style: sans(12.5, color: AppColors.mute, height: 1.4)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 10), child: Text('What stood out', style: serif(26, letterSpacing: -0.4))),
        for (final x in I.insights)
          Reveal(
            index: i++ % 4,
            child: _InsightCard(x.title, x.emoji, x.body, x.severity, x.metric),
          ),
        if (I.savings.isNotEmpty)
          Reveal(
            child: AppCard(
              margin: const EdgeInsets.only(top: 14, bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Eyebrow('Savings potential'),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      CountUpText(value: totalSave, format: (v) => money(v), style: serif(40, letterSpacing: -1)),
                      Padding(padding: const EdgeInsets.only(bottom: 6, left: 4), child: Text('/month', style: sans(13, color: AppColors.mute))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final sv in I.savings)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(sv.title, style: sans(14.5, weight: FontWeight.w600)),
                                const SizedBox(height: 3),
                                Text(sv.body, style: sans(13, color: AppColors.mute, height: 1.45)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text('+${money(sv.monthlySaving)}', style: serif(22, color: AppColors.green)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (I.budget.isNotEmpty)
          Reveal(
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Suggested budget', style: serif(26, letterSpacing: -0.4, height: 1.1)),
                  const SizedBox(height: 2),
                  Text('Bar = this month · white marker = suggested', style: sans(12.5, color: AppColors.mute)),
                  const SizedBox(height: 14),
                  for (final b in I.budget)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(b.category, style: sans(14, weight: FontWeight.w600))),
                              Text.rich(TextSpan(children: [
                                TextSpan(text: '${money(b.current)} → ', style: sans(12, color: AppColors.mute)),
                                TextSpan(text: money(b.suggested), style: sans(12, weight: FontWeight.w700)),
                              ])),
                            ],
                          ),
                          const SizedBox(height: 7),
                          _BudgetBar(current: b.current / bmax, suggested: b.suggested / bmax, color: colorOf(b.category)),
                          const SizedBox(height: 5),
                          Text(b.reason, style: sans(11.5, color: AppColors.mute)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (I.nextMonthEstimate > 0)
          Reveal(
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Eyebrow('Next month forecast'),
                  const SizedBox(height: 4),
                  CountUpText(value: I.nextMonthEstimate, format: (v) => money(v), style: serif(40, letterSpacing: -1)),
                  const SizedBox(height: 4),
                  Text(I.forecastNote, style: sans(12.5, color: AppColors.mute, height: 1.4)),
                ],
              ),
            ),
          ),
        if (I.funFacts.isNotEmpty)
          Reveal(
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Fun facts', style: serif(26, letterSpacing: -0.4, height: 1.1)),
                  const SizedBox(height: 2),
                  Text('Swipe →', style: sans(12.5, color: AppColors.mute)),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 130,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: I.funFacts.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (_, k) => Container(
                        width: 220,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(18)),
                        child: Text(I.funFacts[k], style: sans(13.5, height: 1.45), overflow: TextOverflow.fade),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (I.challenge.title.isNotEmpty)
          Reveal(
            child: AppCard(
              color: AppColors.ink,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Eyebrow('30-day challenge', color: Colors.white.withValues(alpha: 0.55)),
                  const SizedBox(height: 6),
                  Text(I.challenge.title, style: serif(28, color: Colors.white, letterSpacing: -0.4)),
                  const SizedBox(height: 6),
                  Text(I.challenge.body, style: sans(13.5, color: Colors.white.withValues(alpha: 0.75), height: 1.45)),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          child: Text('AI-generated${I.model.isNotEmpty ? ' by ${I.model}' : ''} from your data — double-check anything important.', textAlign: TextAlign.center, style: sans(11.5, color: AppColors.mute)),
        ),
        Center(child: GhostButton('↻ Regenerate', onTap: () => s.generateInsights())),
      ],
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard(this.title, this.emoji, this.body, this.severity, this.metric);
  final String title;
  final String emoji;
  final String body;
  final String severity;
  final String metric;

  @override
  Widget build(BuildContext context) {
    final sev = severity == 'good' ? AppColors.green : (severity == 'warn' ? const Color(0xFFD97706) : AppColors.ink);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(20)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(13)),
            child: Text(emoji.isEmpty ? '💡' : emoji, style: const TextStyle(fontSize: 20)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: sans(14.5, weight: FontWeight.w600)),
                const SizedBox(height: 3),
                Text(body, style: sans(13, color: AppColors.mute, height: 1.45)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 92),
            child: Text(metric, textAlign: TextAlign.right, style: serif(22, color: sev, height: 1.1)),
          ),
        ],
      ),
    );
  }
}

class _BudgetBar extends StatelessWidget {
  const _BudgetBar({required this.current, required this.suggested, required this.color});
  final double current;
  final double suggested;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, cons) {
      final w = cons.maxWidth;
      return SizedBox(
        height: 8,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: Container(decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(99)))),
            Positioned(left: 0, top: 0, bottom: 0, child: _AnimatedWidth(width: w * current.clamp(0.0, 1.0), child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(99))))),
            Positioned(
              left: (w * suggested.clamp(0.0, 1.0)) - 1.5,
              top: -3,
              bottom: -3,
              child: Container(width: 3, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2), border: Border.all(color: AppColors.ink, width: 1))),
            ),
          ],
        ),
      );
    });
  }
}

class _AnimatedWidth extends StatelessWidget {
  const _AnimatedWidth({required this.width, required this.child});
  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: width),
      duration: const Duration(milliseconds: 1000),
      curve: Curves.easeOutCubic,
      builder: (context, w, _) => SizedBox(width: w, child: child),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 6;
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..color = AppColors.soft;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawCircle(c, r, bg);
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, 2 * math.pi * t, false, fg);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.t != t || old.color != color;
}

class _Thinking extends StatefulWidget {
  const _Thinking({required this.count});
  final int count;

  @override
  State<_Thinking> createState() => _ThinkingState();
}

class _ThinkingState extends State<_Thinking> {
  late final List<String> _msgs = [
    'Reading ${widget.count} transactions',
    'Spotting patterns',
    'Weighing the late-night orders',
    'Judging your chai habit (kindly)',
    'Drafting a budget',
    'Almost there',
  ];
  int _k = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 1800), (_) {
      if (mounted) setState(() => _k = (_k + 1) % _msgs.length);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Widget _skeleton(double f) => FractionallySizedBox(
        widthFactor: f,
        child: Container(height: 14, margin: const EdgeInsets.only(top: 10), decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(8))),
      );

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: 26,
      padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
      child: Column(
        children: [
          const LogoOrb(size: 64, float: false),
          const SizedBox(height: 16),
          Text('Gemini is reading your month…', textAlign: TextAlign.center, style: serif(28, letterSpacing: -0.4, height: 1.1)),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: Text('${_msgs[_k]}…', key: ValueKey(_k), style: sans(13, color: AppColors.mute)),
          ),
          const SizedBox(height: 14),
          Align(alignment: Alignment.centerLeft, child: _skeleton(1)),
          Align(alignment: Alignment.centerLeft, child: _skeleton(0.8)),
          Align(alignment: Alignment.centerLeft, child: _skeleton(0.6)),
        ],
      ),
    );
  }
}
