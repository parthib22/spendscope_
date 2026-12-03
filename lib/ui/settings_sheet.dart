import 'package:flutter/material.dart';

import '../data/model_ranking.dart' show bareModel;
import '../state/app_state.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> openSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black45,
    builder: (_) => const _SettingsSheet(),
  );
}

const List<(String, String)> _staticModels = [
  ('auto', 'Auto — newest Flash your key can use (recommended)'),
  ('gemini-flash-latest', 'Flash — always the latest'),
  ('gemini-pro-latest', 'Pro — always the latest (smarter, slower)'),
  ('gemini-flash-lite-latest', 'Flash-Lite — fastest and cheapest'),
];
const String _custom = '__custom__';
const String _separator = '__sep__';
const List<String> _currencies = ['₹', r'$', '€', '£', '¥', 'د.إ'];

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet();

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  late final TextEditingController _key;
  late final TextEditingController _customModel;
  String _sel = 'auto';
  String _currency = '₹';
  bool _hide = true;
  bool _loadingModels = false;
  String? _status;
  bool _inited = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_inited) return;
    _inited = true;
    final s = AppScope.of(context);
    _key = TextEditingController(text: s.settings.apiKey);
    _customModel = TextEditingController();
    _currency = _currencies.contains(s.settings.currency) ? s.settings.currency : '₹';
    final cur = bareModel(s.settings.model).isEmpty ? 'auto' : bareModel(s.settings.model);
    if (_optionIds(s).contains(cur)) {
      _sel = cur;
    } else {
      _sel = _custom;
      _customModel.text = cur;
    }
    if (s.settings.apiKey.isNotEmpty && s.models.isEmpty) _refresh(silent: true);
  }

  @override
  void dispose() {
    _key.dispose();
    _customModel.dispose();
    super.dispose();
  }

  List<String> _optionIds(AppState s) {
    final seen = <String>[];
    for (final m in _staticModels) {
      if (!seen.contains(m.$1)) seen.add(m.$1);
    }
    for (final m in s.models) {
      if (!seen.contains(m.id)) seen.add(m.id);
    }
    return seen;
  }

  String get _picked => _sel == _custom ? (bareModel(_customModel.text).isEmpty ? 'auto' : bareModel(_customModel.text)) : _sel;

  Future<void> _refresh({bool silent = false}) async {
    final s = AppScope.of(context);
    if (_key.text.trim().isEmpty && s.settings.apiKey.isEmpty) {
      if (!silent) setState(() => _status = 'Enter your API key first.');
      return;
    }
    setState(() {
      _loadingModels = true;
      if (!silent) _status = 'Loading…';
    });
    final err = await s.refreshModels(_key.text);
    if (!mounted) return;
    setState(() {
      _loadingModels = false;
      if (err != null) {
        if (!silent) _status = err;
      } else {
        _status = '${s.models.length} models available to your key.';
      }
    });
  }

  InputDecoration _field(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: sans(14, color: AppColors.dim),
        filled: true,
        fillColor: AppColors.soft,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.ink, width: 1.5)),
      );

  Widget _label(String t) => Padding(padding: const EdgeInsets.only(bottom: 7), child: Text(t, style: sans(13, weight: FontWeight.w600)));
  Widget _hint(String t) => Padding(padding: const EdgeInsets.only(top: 6), child: Text(t, style: sans(11.5, color: AppColors.mute, height: 1.4)));

  Widget _dropdown<T>({required T value, required List<DropdownMenuItem<T>> items, required ValueChanged<T?> onChanged}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(14)),
      child: DropdownButton<T>(
        value: value,
        isExpanded: true,
        underline: const SizedBox.shrink(),
        borderRadius: BorderRadius.circular(14),
        dropdownColor: Colors.white,
        icon: const Icon(Icons.expand_more_rounded, color: AppColors.mute),
        style: sans(14),
        items: items,
        onChanged: onChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final inset = MediaQuery.of(context).viewInsets.bottom;
    final safeBottom = MediaQuery.of(context).padding.bottom;
    final statusText = _status ?? (s.models.isNotEmpty ? '${s.models.length} models available to your key.' : 'Auto picks the newest Flash model your key can use. If a model is ever retired, the app switches to a working one by itself.');

    final modelItems = <DropdownMenuItem<String>>[
      for (final m in _staticModels) DropdownMenuItem(value: m.$1, child: Text(m.$2, overflow: TextOverflow.ellipsis)),
      if (s.models.isNotEmpty) DropdownMenuItem(value: _separator, enabled: false, child: Text('── available to your key ──', style: sans(12, color: AppColors.mute))),
      for (final m in s.models)
        if (!_staticModels.any((x) => x.$1 == m.id))
          DropdownMenuItem(value: m.id, child: Text(m.name.isNotEmpty && m.name != m.id ? '${m.name} (${m.id})' : m.id, overflow: TextOverflow.ellipsis)),
      const DropdownMenuItem(value: _custom, child: Text('Custom model name…')),
    ];
    final currentValue = modelItems.any((i) => i.value == _sel) ? _sel : _custom;

    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
        decoration: const BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + safeBottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(child: Container(width: 38, height: 4, margin: const EdgeInsets.only(bottom: 14), decoration: BoxDecoration(color: const Color(0xFFD9D9DD), borderRadius: BorderRadius.circular(9)))),
              Text('Settings', style: serif(34, letterSpacing: -0.7)),
              const SizedBox(height: 14),
              _label('Gemini API key'),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _key,
                      obscureText: _hide,
                      autocorrect: false,
                      enableSuggestions: false,
                      style: sans(14),
                      decoration: _field('AIza…'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleIconButton(icon: _hide ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 44, background: AppColors.soft, tooltip: 'Show key', onTap: () => setState(() => _hide = !_hide)),
                ],
              ),
              _hint('Stored only on this device. Get one free at aistudio.google.com/apikey'),
              const SizedBox(height: 16),
              _label('Gemini model'),
              _dropdown<String>(
                value: currentValue,
                items: modelItems,
                onChanged: (v) {
                  if (v == null || v == _separator) return;
                  setState(() => _sel = v);
                },
              ),
              if (_sel == _custom) ...[
                const SizedBox(height: 8),
                TextField(controller: _customModel, autocorrect: false, enableSuggestions: false, style: sans(14), decoration: _field('type any model id, e.g. gemini-3.8-flash')),
              ],
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: GhostButton(_loadingModels ? 'Loading…' : '↻ Load models available to my key', small: true, background: AppColors.soft, onTap: _loadingModels ? null : () => _refresh()),
              ),
              _hint(statusText),
              const SizedBox(height: 16),
              _label('Currency symbol'),
              _dropdown<String>(
                value: _currency,
                items: [for (final c in _currencies) DropdownMenuItem(value: c, child: Text(c))],
                onChanged: (v) => setState(() => _currency = v ?? _currency),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Tappable(
                    onTap: () async {
                      final nav = Navigator.of(context);
                      await s.clearData();
                      nav.pop();
                    },
                    child: Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text('Clear saved data', style: sans(14, color: AppColors.red, weight: FontWeight.w600))),
                  ),
                  PrimaryButton('Save', onTap: () {
                    s.saveSettings(AppSettings(apiKey: _key.text.trim(), model: _picked, currency: _currency));
                    Navigator.of(context).pop();
                  }),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
