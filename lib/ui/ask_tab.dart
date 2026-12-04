import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'overview_tab.dart' show kTabPadding;
import 'theme.dart';
import 'widgets.dart';

const List<String> _suggestions = [
  'What was my most expensive day, and why?',
  'Where could I cut ₹2,000 next month?',
  'How much did I spend after midnight?',
  'Which app do I use the most?',
  'Compare my first week to the rest',
];

class AskTab extends StatefulWidget {
  const AskTab({super.key});

  @override
  State<AskTab> createState() => _AskTabState();
}

class _AskTabState extends State<AskTab> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  int _lastCount = 0;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  void _send(AppState s, String q) {
    final t = q.trim();
    if (t.isEmpty) return;
    _input.clear();
    s.ask(t);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final keyboard = MediaQuery.of(context).viewInsets.bottom > 0;
    final bottomSafe = MediaQuery.of(context).padding.bottom;
    final count = s.chat.length + (s.asking ? 1 : 0);
    if (count != _lastCount) {
      _lastCount = count;
      _toEnd();
    }
    final cur = s.settings.currency;

    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: kTabPadding.copyWith(bottom: 12),
            children: [
              const PageTitle(title: 'Ask', sub: 'Chat with your spends'),
              if (s.chat.isEmpty) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Ask your spends', style: serif(26, letterSpacing: -0.4, height: 1.1)),
                      const SizedBox(height: 4),
                      Text('Powered by Gemini. Ask anything about this month — totals, comparisons, habits, ideas.', style: sans(12.5, color: AppColors.mute)),
                    ],
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final q in _suggestions)
                      Tappable(
                        onTap: () => _send(s, q.replaceAll('₹', cur)),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(18)),
                          child: Text(q.replaceAll('₹', cur), style: sans(13, weight: FontWeight.w500)),
                        ),
                      ),
                  ],
                ),
              ],
              for (final m in s.chat) _Bubble(m),
              if (s.asking) const _Typing(),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, keyboard ? 10 : 96 + bottomSafe),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 4, 6, 4),
            decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(999)),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (v) => _send(s, v),
                    style: sans(14.5),
                    decoration: InputDecoration(border: InputBorder.none, hintText: 'Ask about your spending…', hintStyle: sans(14.5, color: AppColors.dim)),
                  ),
                ),
                Tappable(
                  onTap: () => _send(s, _input.text),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(color: AppColors.ink, shape: BoxShape.circle),
                    child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 19),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.m);
  final ChatMsg m;

  @override
  Widget build(BuildContext context) {
    final me = m.role == 'user';
    final bg = me ? AppColors.ink : (m.bad ? const Color(0xFFFFEAEA) : AppColors.card);
    final fg = me ? Colors.white : (m.bad ? const Color(0xFFA02025) : AppColors.ink);
    return Reveal(
      durationMs: 400,
      offset: 10,
      child: Align(
        alignment: me ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(20),
              topRight: const Radius.circular(20),
              bottomLeft: Radius.circular(me ? 20 : 6),
              bottomRight: Radius.circular(me ? 6 : 20),
            ),
          ),
          child: SelectableText(m.text, style: sans(14, color: fg, height: 1.5)),
        ),
      ),
    );
  }
}

class _Typing extends StatefulWidget {
  const _Typing();

  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: const BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20), bottomLeft: Radius.circular(6), bottomRight: Radius.circular(20)),
        ),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var k = 0; k < 3; k++)
                Container(
                  width: 7,
                  height: 7,
                  margin: EdgeInsets.only(right: k < 2 ? 5 : 0),
                  decoration: BoxDecoration(color: AppColors.mute.withValues(alpha: 0.35 + 0.65 * (((_c.value * 3 - k) % 3) < 1 ? 1 - ((_c.value * 3 - k) % 3) : 0)), shape: BoxShape.circle),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
