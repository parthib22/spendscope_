import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/analytics.dart';
import '../state/app_state.dart';
import 'charts.dart';
import 'format.dart';
import 'overview_tab.dart' show kTabPadding;
import 'theme.dart';
import 'widgets.dart';

class PatternsTab extends StatelessWidget {
  const PatternsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final a = s.a!;
    final h = a.highlights;
    final money = s.money;
    final flexTotal = a.flexTotal == 0 ? 1.0 : a.flexTotal;
    final wmax = math.max(1.0, a.weeks.fold<double>(0, (m, w) => math.max(m, w.flex)));
    final ratio = h.weekendFlexPerDay / (h.weekdayFlexPerDay == 0 ? 1 : h.weekdayFlexPerDay);
    final qcShare = h.quickCommerceTotal / flexTotal;
    var i = 0;

    Widget heading(String t, String sub) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t, style: serif(26, letterSpacing: -0.4, height: 1.1)),
            const SizedBox(height: 2),
            Text(sub, style: sans(12.5, color: AppColors.mute)),
            const SizedBox(height: 14),
          ],
        );

    Widget stat(IconData icon, List<InlineSpan> spans) => Reveal(
          index: i++ % 6,
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(20)),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(14)),
                  child: Icon(icon, size: 20, color: AppColors.ink),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text.rich(TextSpan(style: sans(13.5, color: AppColors.mute, height: 1.45), children: spans))),
              ],
            ),
          ),
        );
    TextSpan b(String t) => TextSpan(text: t, style: sans(13.5, weight: FontWeight.w600));

    return ListView(
      padding: kTabPadding.copyWith(bottom: 120 + MediaQuery.of(context).padding.bottom),
      children: [
        const PageTitle(title: 'Patterns', sub: 'When and how you spend'),
        Reveal(
          index: i++,
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading('Your spending clock', 'When in the day the money leaves · midnight at the top'),
                SpendingClock(analytics: a, money: money),
              ],
            ),
          ),
        ),
        Reveal(
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading('Week × hour heatmap', 'Brighter = more spent · tap a cell'),
                Heatmap(analytics: a, money: money),
              ],
            ),
          ),
        ),
        Reveal(
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading('Busiest weekdays', 'Total flexible spend by weekday'),
                WeekdayBars(totals: a.weekdayTotals),
              ],
            ),
          ),
        ),
        Reveal(
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading('Week by week', 'Flexible spend per 7-day block'),
                for (var k = 0; k < a.weeks.length; k++) _weekRow(a, k, wmax, money),
              ],
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 10), child: Text('Habits, measured', style: serif(26, letterSpacing: -0.4))),
        stat(Icons.monetization_on_outlined, [
          b('${h.smallTicketCount} purchases under ${money(h.smallTicketThreshold)}'),
          TextSpan(text: ' — ${pct(h.smallTicketCount / a.count)} of all transactions, adding up to ${money(h.smallTicketTotal)}.'),
        ]),
        stat(Icons.nightlight_outlined, [
          b('${h.lateNightCount} late-night buys'),
          const TextSpan(text: ' (midnight–5 AM) totalling '),
          b(money(h.lateNightTotal)),
          TextSpan(text: ' — ${pct(h.lateNightTotal / flexTotal)} of flexible spend.'),
        ]),
        stat(Icons.bolt_rounded, [
          b('${pct(qcShare)} of flexible spend'),
          TextSpan(text: ' went to quick-commerce apps: ${money(h.quickCommerceTotal)} over ${h.quickCommerceCount} orders (${money(h.quickCommerceTotal / math.max(1, h.quickCommerceCount))} each).'),
        ]),
        stat(Icons.inventory_2_outlined, [
          b('${h.deliveryCount} food-delivery orders'),
          TextSpan(text: ' cost ${money(h.deliveryTotal)} — about ${money(h.deliveryTotal / math.max(1, h.deliveryCount))} per order.'),
        ]),
        stat(Icons.calendar_today_outlined, [
          const TextSpan(text: 'Weekdays average '),
          b('${money(h.weekdayFlexPerDay)}/day'),
          const TextSpan(text: ', weekends '),
          b('${money(h.weekendFlexPerDay)}/day'),
          TextSpan(text: ' — weekends are ${ratio >= 1 ? '${pct(ratio - 1)} higher' : '${pct(1 - ratio)} lower'}. ${kDaysLong[h.priciestWeekday]} is your costliest day overall.'),
        ]),
        stat(Icons.receipt_long_outlined, [
          b('${h.sameMinuteBatches} times'),
          const TextSpan(text: ' you logged several purchases in the same minute — batch logging is fine, but it can hide impulse buys.'),
        ]),
      ],
    );
  }

  Widget _weekRow(Analytics a, int k, double wmax, String Function(num) money) {
    final w = a.weeks[k];
    final partial = k == a.weeks.length - 1 && a.period.days % 7 != 0;
    final prev = k > 0 ? a.weeks[k - 1].flex : null;
    final double? d = (prev != null && prev != 0 && !partial) ? (w.flex - prev) / prev : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: w.label, style: sans(14, weight: FontWeight.w600)),
                  if (partial) TextSpan(text: ' (partial)', style: sans(11.5, color: AppColors.dim)),
                  if (d != null)
                    TextSpan(
                      text: '  ${d > 0 ? '▲' : '▼'} ${(d.abs() * 100).round()}%',
                      style: sans(11.5, color: d > 0 ? AppColors.red : AppColors.green, weight: FontWeight.w600),
                    ),
                ])),
              ),
              Text(money(w.flex), style: sans(13, color: AppColors.mute)),
            ],
          ),
          const SizedBox(height: 7),
          TrackBar(fraction: w.flex / wmax, color: AppColors.ink, height: 6, delayMs: k * 70),
        ],
      ),
    );
  }
}
