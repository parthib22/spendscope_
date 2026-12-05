import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/analytics.dart';
import '../data/gemini.dart' as gemini;
import '../data/gemini.dart' show Insights;
import '../data/model_ranking.dart' show bareModel;
import '../ui/format.dart';
import '../ui/theme.dart';

final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey<ScaffoldMessengerState>();

enum AiStatus { idle, loading, done, error }

class ChatMsg {
  const ChatMsg(this.role, this.text, {this.bad = false});
  final String role; // 'user' | 'model'
  final String text;
  final bool bad;
}

class AppSettings {
  const AppSettings({this.apiKey = '', this.model = 'gemini-flash-latest', this.currency = '₹'});
  final String apiKey;
  final String model;
  final String currency;

  Map<String, dynamic> toJson() => {'apiKey': apiKey, 'model': model, 'currency': currency};
  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        apiKey: '${j['apiKey'] ?? ''}',
        model: '${j['model'] ?? 'gemini-flash-latest'}',
        currency: '${j['currency'] ?? '₹'}',
      );
}

class AppState extends ChangeNotifier {
  late SharedPreferences _p;

  AppSettings settings = const AppSettings();
  List<gemini.ModelEntry> models = [];

  String csv = '';
  String fileName = '';
  Analytics? a;
  Insights? insights;
  Map<String, String> overrides = {};
  final List<ChatMsg> chat = [];
  AiStatus ai = AiStatus.idle;
  String aiError = '';
  bool asking = false;

  int tab = 0;

  /// Scroll offset of the Overview list; the top bar uses it to swap the app name for the month.
  final ValueNotifier<double> overviewScroll = ValueNotifier<double>(0);
  bool includeRent = false;
  bool dailyCumulative = false;

  /// Set by the root widget so the state can ask the UI to open Settings.
  VoidCallback? onNeedSettings;

  String money(num n) => '${settings.currency}${fmtInt(n)}';

  // ───────────────────────── persistence ─────────────────────────

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    try {
      final s = _p.getString('ss.settings');
      if (s != null) settings = AppSettings.fromJson((jsonDecode(s) as Map).cast<String, dynamic>());
    } catch (_) {}
    try {
      final m = _p.getString('ss.models');
      if (m != null) {
        models = (jsonDecode(m) as List).map((e) => gemini.ModelEntry.fromJson((e as Map).cast<String, dynamic>())).toList();
      }
    } catch (_) {}
    await _restore();
  }

  Future<void> _restore() async {
    final saved = _p.getString('ss.csv');
    if (saved == null) return;
    try {
      Map<String, String> ov = {};
      final o = _p.getString('ss.overrides');
      if (o != null) ov = (jsonDecode(o) as Map).map((k, v) => MapEntry('$k', '$v'));
      final result = analyze(saved, ov);
      csv = saved;
      fileName = _p.getString('ss.name') ?? '';
      overrides = ov;
      a = result;
      final i = _p.getString('ss.insights');
      if (i != null) {
        try {
          final j = (jsonDecode(i) as Map).cast<String, dynamic>();
          insights = Insights.fromJson(j, model: '${j['model'] ?? ''}');
        } catch (_) {}
      }
      ai = insights != null ? AiStatus.done : AiStatus.idle;
    } catch (_) {
      // a stale or corrupt saved file just means "start fresh"
    }
  }

  void _saveSettings() => _p.setString('ss.settings', jsonEncode(settings.toJson()));

  // ───────────────────────── toast & haptics ─────────────────────────

  void toast(String msg, {int ms = 2600}) {
    final m = messengerKey.currentState;
    if (m == null) return;
    m
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(msg, textAlign: TextAlign.center, style: sans(13.5, color: Colors.white, weight: FontWeight.w500)),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        elevation: 6,
        shape: const StadiumBorder(),
        margin: const EdgeInsets.fromLTRB(28, 0, 28, 96),
        duration: Duration(milliseconds: ms),
      ));
  }

  void buzz() => HapticFeedback.selectionClick();

  // ───────────────────────── data ─────────────────────────

  Future<bool> loadCsv(String text, String name) async {
    try {
      final result = analyze(text);
      csv = text;
      fileName = name.isEmpty ? 'expenses.csv' : name;
      a = result;
      insights = null;
      overrides = {};
      chat.clear();
      ai = AiStatus.idle;
      aiError = '';
      tab = 0;
      overviewScroll.value = 0;
      await _p.setString('ss.csv', text);
      await _p.setString('ss.name', fileName);
      await _p.remove('ss.insights');
      await _p.remove('ss.overrides');
      notifyListeners();
      if (result.skippedRows.isNotEmpty) toast('Loaded · ${result.skippedRows.length} row(s) skipped');
      HapticFeedback.mediumImpact();
      if (settings.apiKey.isNotEmpty) generateInsights(auto: true);
      return true;
    } on AnalyticsException catch (e) {
      toast('⚠️ ${e.message}', ms: 4200);
    } catch (e) {
      toast('⚠️ $e', ms: 4200);
    }
    return false;
  }

  Future<void> clearData() async {
    for (final k in ['csv', 'name', 'insights', 'overrides']) {
      await _p.remove('ss.$k');
    }
    a = null;
    overviewScroll.value = 0;
    insights = null;
    csv = '';
    overrides = {};
    chat.clear();
    ai = AiStatus.idle;
    notifyListeners();
    toast('Saved data cleared');
  }

  // ───────────────────────── settings ─────────────────────────

  void saveSettings(AppSettings s) {
    settings = s;
    _saveSettings();
    notifyListeners();
    toast('Saved ✓');
  }

  /// If the saved model was retired and the client switched, remember the working one.
  bool _noteModel(String used) {
    final u = bareModel(used);
    final cur = bareModel(settings.model);
    if (u.isEmpty || cur == 'auto' || cur.isEmpty || cur == u) return false;
    settings = AppSettings(apiKey: settings.apiKey, model: u, currency: settings.currency);
    _saveSettings();
    toast("Model $cur isn't available any more — switched to $u", ms: 5000);
    return true;
  }

  Future<String?> refreshModels(String apiKey) async {
    final key = apiKey.trim().isEmpty ? settings.apiKey : apiKey.trim();
    if (key.isEmpty) return 'Enter your API key first.';
    try {
      models = await gemini.listModels(key);
      await _p.setString('ss.models', jsonEncode(models.map((m) => m.toJson()).toList()));
      notifyListeners();
      return null;
    } catch (e) {
      return '⚠️ $e';
    }
  }

  // ───────────────────────── Gemini ─────────────────────────

  Future<void> generateInsights({bool auto = false}) async {
    if (a == null) return;
    if (settings.apiKey.isEmpty) {
      toast('Add your Gemini API key first');
      onNeedSettings?.call();
      return;
    }
    if (ai == AiStatus.loading) return;
    ai = AiStatus.loading;
    aiError = '';
    notifyListeners();
    try {
      final r = await gemini.generateInsights(a!, settings.apiKey, settings.model, settings.currency);
      insights = r.insights;
      overrides = r.overrides;
      final switched = _noteModel(r.modelUsed);
      await _p.setString('ss.insights', jsonEncode(r.insights.toJson()));
      await _p.setString('ss.overrides', jsonEncode(overrides));
      if (overrides.isNotEmpty) a = analyze(csv, overrides);
      ai = AiStatus.done;
      HapticFeedback.mediumImpact();
      if (!switched) toast('✨ AI insights are ready');
    } catch (e) {
      ai = AiStatus.error;
      aiError = '$e';
    }
    notifyListeners();
  }

  Future<void> ask(String question) async {
    final q = question.trim();
    if (q.isEmpty || a == null || asking) return;
    if (settings.apiKey.isEmpty) {
      toast('Add your Gemini API key first');
      onNeedSettings?.call();
      return;
    }
    final history = chat.where((m) => !m.bad).map((m) => gemini.ChatTurn(m.role, m.text)).toList();
    chat.add(ChatMsg('user', q));
    asking = true;
    notifyListeners();
    try {
      final r = await gemini.ask(a!, settings.apiKey, settings.model, settings.currency, history, q);
      _noteModel(r.modelUsed);
      chat.add(ChatMsg('model', r.text.trim()));
    } catch (e) {
      chat.add(ChatMsg('model', '$e', bad: true));
    }
    asking = false;
    notifyListeners();
  }

  // ───────────────────────── view state ─────────────────────────

  void setTab(int i) {
    if (i == tab) return;
    tab = i;
    HapticFeedback.selectionClick();
    notifyListeners();
  }

  void toggleRent() {
    includeRent = !includeRent;
    HapticFeedback.selectionClick();
    notifyListeners();
  }

  void setDailyMode({required bool cumulative}) {
    if (dailyCumulative == cumulative) return;
    dailyCumulative = cumulative;
    HapticFeedback.selectionClick();
    notifyListeners();
  }
}

/// Makes [AppState] available to the whole widget tree.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope missing above this widget');
    return scope!.notifier!;
  }
}
