import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'ask_tab.dart';
import 'home_screen.dart';
import 'insights_tab.dart';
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
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text.rich(TextSpan(children: [
                        TextSpan(text: 'Spend', style: serif(26, letterSpacing: -0.4)),
                        TextSpan(text: 'Scope', style: serif(26, letterSpacing: -0.4, color: AppColors.mute, style: FontStyle.italic)),
                      ])),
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
