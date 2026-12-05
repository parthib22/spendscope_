import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/analytics.dart';
import '../state/app_state.dart';
import 'charts.dart';
import 'format.dart';
import 'story.dart';
import 'theme.dart';
import 'widgets.dart';

const EdgeInsets kTabPadding = EdgeInsets.fromLTRB(16, 6, 16, 120);

class OverviewTab extends StatefulWidget {
  const OverviewTab({super.key});

  @override
  State<OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<OverviewTab> {
  final ScrollController _sc = ScrollController();

  @override
  void initState() {
    super.initState();
    _sc.addListener(_onScroll);
  }

  void _onScroll() {
    final state = context.getInheritedWidgetOfExactType<AppScope>()?.notifier;
    if (state != null && _sc.hasClients) state.overviewScroll.value = _sc.offset;
  }

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final a = s.a!;
    final h = a.highlights;
    final money = s.money;
    final fixedPct = a.total == 0 ? 0.0 : a.fixedTotal / a.total * 100;
    final nsd = h.noSpendDays;
    final topM = a.merchants.where((m) => m.category != 'Rent').take(7).toList();
    final maxM = topM.isEmpty ? 1.0 : topM.first.total;
    final topTx = a.topExpenses.where((e) => e.category != 'Rent').take(5).toList();
    final month = monthOf(a.period.start);
    var i = 0;

    final catList = a.categories.where((c) => s.includeRent || c.name != 'Rent').toList();
    final catTotal = catList.fold<double>(0, (t, c) => t + c.total);
    final catMax = catList.isEmpty ? 1.0 : catList.first.total;
    final catCount = catList.fold<int>(0, (t, c) => t + c.count);

    return ListView(
      controller: _sc,
      padding: kTabPadding.copyWith(bottom: 120 + MediaQuery.of(context).padding.bottom),
      children: [
        PageTitle(title: month.month, italic: '${month.year}'),

        // ── hero ──
        Reveal(
          index: i++,
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(28)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: CustomPaint(
                painter: const _HeroStripes(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Eyebrow('Total spent · ${a.period.days} days', color: Colors.white.withValues(alpha: 0.55)),
                      const SizedBox(height: 8),
                      CountUpText(value: a.total, format: (v) => money(v), durationMs: 1400, style: serif(68, color: Colors.white, letterSpacing: -1.5, height: 1.0)),
                      const SizedBox(height: 6),
                      Text('${fmtInt(a.count)} transactions · ${money(a.avgPerDay)} a day', style: sans(13, color: Colors.white.withValues(alpha: 0.6))),
                      const SizedBox(height: 14),
                      Sparkline(analytics: a),
                      const SizedBox(height: 14),
                      SplitBar(fixed: a.fixedTotal, flex: a.flexTotal),
                      const SizedBox(height: 9),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _legend('Fixed', money(a.fixedTotal)),
                          _legend('Flexible', money(a.flexTotal)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Tappable(
                        scale: 0.98,
                        onTap: () => openStory(context),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(width: 13, height: 13, child: CustomPaint(painter: _PlayTriangle())),
                              const SizedBox(width: 9),
                              Text('Play your month', style: sans(15, weight: FontWeight.w600, height: 1.2)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),

        // ── tiles ──
        Reveal(
          index: i++,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _MoneyTile(label: 'Flexible / day', value: a.flexAvgPerDay, desc: 'excluding rent')),
                      const SizedBox(width: 12),
                      Expanded(child: _MoneyTile(label: 'Median purchase', value: a.medianTxn, desc: '${h.smallTicketCount} of ${a.count} under ${money(h.smallTicketThreshold)}')),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _MoneyTile(
                          label: 'Biggest buy',
                          value: topTx.isNotEmpty ? topTx.first.amount : a.maxTxn,
                          desc: topTx.isNotEmpty ? '${topTx.first.merchant} · ${shortDay(topTx.first.date)}' : '',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Tile(
                          label: 'No-spend days',
                          value: CountUpText(value: nsd.toDouble(), format: (v) => fmtInt(v), style: serif(36, letterSpacing: -0.8)),
                          desc: nsd > 0 ? 'longest streak ${h.longestNoSpendStreak} day${h.longestNoSpendStreak > 1 ? 's' : ''}' : 'every day had a purchase',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // ── categories ──
        Reveal(
          index: i++,
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Where it went', style: serif(26, letterSpacing: -0.4, height: 1.1))),
                    Tappable(
                      onTap: s.toggleRent,
                      child: Row(
                        children: [
                          Text('Include rent', style: sans(12, color: AppColors.mute, weight: FontWeight.w600)),
                          const SizedBox(width: 8),
                          MiniSwitch(on: s.includeRent),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text('${money(catTotal)} across $catCount purchases', style: sans(12.5, color: AppColors.mute)),
                const SizedBox(height: 14),
                SegmentBar(key: ValueKey(s.includeRent), items: [for (final c in catList) (color: colorOf(c.name), value: c.total)]),
                const SizedBox(height: 16),
                for (var k = 0; k < math.min(8, catList.length); k++) _CategoryRow(key: ValueKey('${s.includeRent}-${catList[k].name}'), stat: catList[k], total: catTotal, max: catMax, index: k, money: money, first: k == 0),
              ],
            ),
          ),
        ),

        // ── daily ──
        Reveal(
          index: i++,
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Day by day', style: serif(26, letterSpacing: -0.4, height: 1.1)),
                const SizedBox(height: 4),
                Text('Flexible spend, rent excluded · drag to scrub', style: sans(12.5, color: AppColors.mute)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Chip2(label: 'Daily', on: !s.dailyCumulative, onTap: () => s.setDailyMode(cumulative: false)),
                    const SizedBox(width: 6),
                    Chip2(label: 'Cumulative', on: s.dailyCumulative, onTap: () => s.setDailyMode(cumulative: true)),
                  ],
                ),
                const SizedBox(height: 12),
                DailyChart(analytics: a, cumulative: s.dailyCumulative, money: money),
              ],
            ),
          ),
        ),

        // ── merchants ──
        Reveal(
          index: i++,
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Top merchants', style: serif(26, letterSpacing: -0.4, height: 1.1)),
                const SizedBox(height: 4),
                Text('Where your money keeps going back to', style: sans(12.5, color: AppColors.mute)),
                const SizedBox(height: 14),
                for (var k = 0; k < topM.length; k++)
                  Padding(
                    padding: EdgeInsets.only(bottom: k == topM.length - 1 ? 2 : 13),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              alignment: Alignment.center,
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(8)),
                              child: Text('${k + 1}', style: sans(11, color: AppColors.mute, weight: FontWeight.w600)),
                            ),
                            Expanded(child: Text(topM[k].name, overflow: TextOverflow.ellipsis, style: sans(13.5, weight: FontWeight.w600))),
                            Text('${money(topM[k].total)} · ${topM[k].count}×', style: sans(13.5, color: AppColors.mute)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        TrackBar(fraction: topM[k].total / maxM, color: colorOf(topM[k].category), height: 6, delayMs: k * 80),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),

        // ── biggest purchases ──
        Reveal(
          index: i++,
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Biggest purchases', style: serif(26, letterSpacing: -0.4, height: 1.1)),
                const SizedBox(height: 4),
                Text('Excluding rent', style: sans(12.5, color: AppColors.mute)),
                const SizedBox(height: 12),
                for (var k = 0; k < topTx.length; k++)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(border: k == 0 ? null : const Border(top: BorderSide(color: AppColors.line))),
                    child: Row(
                      children: [
                        CategoryIconBox(topTx[k].category),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(topTx[k].merchant, overflow: TextOverflow.ellipsis, style: sans(14, weight: FontWeight.w600)),
                              Text('${topTx[k].category} · ${shortDay(topTx[k].date)}, ${hourLabel(topTx[k].hour)}', style: sans(11.5, color: AppColors.mute)),
                            ],
                          ),
                        ),
                        Text(money(topTx[k].amount), style: sans(15, weight: FontWeight.w600)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (a.skippedRows.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text("${a.skippedRows.length} row(s) couldn't be read and were skipped.", textAlign: TextAlign.center, style: sans(11.5, color: AppColors.mute)),
          ),
      ],
    );
  }

  static Widget _legend(String label, String value) => Text.rich(
        TextSpan(children: [
          TextSpan(text: '$label ', style: sans(12, color: Colors.white.withValues(alpha: 0.6))),
          TextSpan(text: value, style: sans(12, color: Colors.white, weight: FontWeight.w600)),
        ]),
      );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.value, required this.desc});
  final String label;
  final Widget value;
  final String desc;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 15, 15, 14),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(label),
          const SizedBox(height: 9),
          value,
          const SizedBox(height: 5),
          Text(desc, style: sans(11.5, color: AppColors.mute, height: 1.35)),
        ],
      ),
    );
  }
}

class _MoneyTile extends StatelessWidget {
  const _MoneyTile({required this.label, required this.value, required this.desc});
  final String label;
  final double value;
  final String desc;

  @override
  Widget build(BuildContext context) {
    final money = AppScope.of(context).money;
    return _Tile(
      label: label,
      value: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: CountUpText(value: value, format: (v) => money(v), style: serif(36, letterSpacing: -0.8))),
      desc: desc,
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({super.key, required this.stat, required this.total, required this.max, required this.index, required this.money, required this.first});
  final CatStat stat;
  final double total;
  final double max;
  final int index;
  final String Function(num) money;
  final bool first;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: first ? null : const Border(top: BorderSide(color: AppColors.line))),
      child: Column(
        children: [
          Row(
            children: [
              CategoryIconBox(stat.name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(stat.name, style: sans(14, weight: FontWeight.w600)),
                    Text('${stat.count} purchase${stat.count == 1 ? '' : 's'}', style: sans(11.5, color: AppColors.mute)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(money(stat.total), style: sans(14, weight: FontWeight.w600)),
                  Text(pct(total == 0 ? 0 : stat.total / total), style: sans(11.5, color: AppColors.mute)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 9),
          Padding(
            padding: const EdgeInsets.only(left: 52),
            child: TrackBar(fraction: stat.total / max, color: colorOf(stat.name), delayMs: index * 70),
          ),
        ],
      ),
    );
  }
}


/// The hero's faint diagonal texture: repeating-linear-gradient(135deg, white 2.8% 0 2px, transparent 2px 7px).
class _HeroStripes extends CustomPainter {
  const _HeroStripes();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.028)
      ..strokeWidth = 2
      ..isAntiAlias = true;
    final root2 = math.sqrt2;
    final maxC = size.width + size.height;
    for (var k = 0; k * 7 * root2 < maxC + 14; k++) {
      final c = (k * 7 + 1) * root2; // line x + y = c, i.e. a "/" stripe
      canvas.drawLine(Offset(c, 0), Offset(0, c), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _HeroStripes old) => false;
}

class _PlayTriangle extends CustomPainter {
  const _PlayTriangle();

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    final path = Path()
      ..moveTo(6 * k, 4 * k)
      ..lineTo(20 * k, 12 * k)
      ..lineTo(6 * k, 20 * k)
      ..close();
    canvas.drawPath(path, Paint()..color = AppColors.ink);
  }

  @override
  bool shouldRepaint(covariant _PlayTriangle old) => false;
}
