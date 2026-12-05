import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'ask_tab.dart';
import 'home_screen.dart';
import 'insights_tab.dart';
import 'format.dart';
import 'overview_tab.dart';
import 'patterns_tab.dart';
import 'settings_sheet.dart';
import 'theme.dart';
import 'widgets.dart';

class MainShell extends StatelessWidget {
  const MainShell({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final keyboard = MediaQuery.of(context).viewInsets.bottom > 0;
    final safeBottom = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: AppColors.bg,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        bottom: false,
        minimum: const EdgeInsets.only(top: 14),
        child: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _TopTitle(tab: s.tab, scroll: s.overviewScroll, month: monthOf(s.a!.period.start).month, year: monthOf(s.a!.period.start).year),
                      Row(children: [
                        CircleIconButton(icon: Icons.add_rounded, tooltip: 'Load another CSV', onTap: () => pickCsv(context)),
                        const SizedBox(width: 6),
                        CircleIconButton(icon: Icons.settings_outlined, tooltip: 'Settings', onTap: () => openSettingsSheet(context)),
                      ]),
                    ],
                  ),
                ),
                Expanded(
                  child: IndexedStack(
                    index: s.tab,
                    children: [
                      for (final entry in const [OverviewTab(), InsightsTab(), PatternsTab(), AskTab()].asMap().entries)
                        TabEnter(active: s.tab == entry.key, child: entry.value),
                    ],
                  ),
                ),
              ],
            ),
            if (!keyboard)
              Positioned(
                left: 0,
                right: 0,
                bottom: (safeBottom > 12 ? safeBottom : 12).toDouble(),
                child: Center(child: _NavPill(index: s.tab, onTap: s.setTab)),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavPill extends StatelessWidget {
  const _NavPill({required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  static const double _slot = 56;
  static const List<(IconData, String)> _items = [
    (Icons.home_outlined, 'Overview'),
    (Icons.auto_awesome_outlined, 'Insights'),
    (Icons.pie_chart_outline_rounded, 'Patterns'),
    (Icons.chat_bubble_outline_rounded, 'Ask'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _slot * 4 + 14,
      height: 64,
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 34, offset: const Offset(0, 14))],
      ),
      child: Stack(
        children: [
          AnimatedPositioned(
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
            left: index * _slot + 3,
            width: _slot - 6,
            top: 0,
            bottom: 0,
            child: Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(25))),
          ),
          Row(
            children: [
              for (var k = 0; k < _items.length; k++)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(k),
                  child: Semantics(
                    button: true,
                    label: _items[k].$2,
                    child: SizedBox(
                      width: _slot,
                      height: 50,
                      child: Icon(_items[k].$1, size: 22, color: k == index ? AppColors.ink : Colors.white.withValues(alpha: 0.62)),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}


/// Top-left title. It shows "SpendScope" on the Overview, and cross-fades (with a small vertical slide)
/// to the month and year when you scroll the big month title away, or open any other tab.
class _TopTitle extends StatefulWidget {
  const _TopTitle({required this.tab, required this.scroll, required this.month, required this.year});
  final int tab;
  final ValueListenable<double> scroll;
  final String month;
  final int year;

  @override
  State<_TopTitle> createState() => _TopTitleState();
}

class _TopTitleState extends State<_TopTitle> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 380), value: widget.tab == 0 ? 0 : 1);

  @override
  void didUpdateWidget(covariant _TopTitle old) {
    super.didUpdateWidget(old);
    if (widget.tab != 0) {
      _c.forward();
    } else {
      _c.reverse();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brand = Text.rich(
      TextSpan(children: [
        TextSpan(text: 'Spend', style: serif(22, letterSpacing: -0.3, color: AppColors.ink.withValues(alpha: 0.72))),
        TextSpan(text: 'Scope', style: serif(22, letterSpacing: -0.3, color: AppColors.mute.withValues(alpha: 0.85), style: FontStyle.italic)),
      ]),
      maxLines: 1,
    );
    final month = Text.rich(
      TextSpan(children: [
        TextSpan(text: widget.month, style: serif(22, letterSpacing: -0.3, color: AppColors.ink.withValues(alpha: 0.72))),
        TextSpan(text: ' ${widget.year}', style: serif(22, letterSpacing: -0.3, color: AppColors.mute.withValues(alpha: 0.85), style: FontStyle.italic)),
      ]),
      maxLines: 1,
    );
    return AnimatedBuilder(
      animation: Listenable.merge([_c, widget.scroll]),
      builder: (context, _) {
        final tabP = Curves.easeOutCubic.transform(_c.value);
        // the big page title is gone after ~56 px of scrolling; fade over the last stretch
        final scrollP = ((widget.scroll.value - 20) / 36).clamp(0.0, 1.0);
        final p = tabP + (1 - tabP) * scrollP;
        return SizedBox(
          height: 30,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Opacity(opacity: 1 - p, child: Transform.translate(offset: Offset(0, -10 * p), child: brand)),
              Opacity(opacity: p, child: Transform.translate(offset: Offset(0, 10 * (1 - p)), child: month)),
            ],
          ),
        );
      },
    );
  }
}
