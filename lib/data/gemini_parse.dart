// Pure parsing/schema helpers for the Gemini client (no networking, no Flutter),
// so they can be unit-tested. Port of the non-network half of the Rust `gemini.rs`.

import 'dart:convert';

import 'analytics.dart' show allCategories;

// ───────────────────────── structured output ─────────────────────────

String _s(dynamic v) => v is String ? v : (v == null ? '' : v.toString());
double _n(dynamic v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) ?? 0 : 0);
List<Map<String, dynamic>> _list(dynamic v) =>
    v is List ? v.whereType<Map>().map((m) => m.cast<String, dynamic>()).toList() : const [];

class Archetype {
  const Archetype({this.title = '', this.emoji = '', this.description = ''});
  factory Archetype.fromJson(Map<String, dynamic>? j) =>
      j == null ? const Archetype() : Archetype(title: _s(j['title']), emoji: _s(j['emoji']), description: _s(j['description']));
  final String title;
  final String emoji;
  final String description;
}

class Insight {
  const Insight({this.title = '', this.emoji = '', this.body = '', this.severity = 'info', this.metric = ''});
  factory Insight.fromJson(Map<String, dynamic> j) => Insight(
        title: _s(j['title']),
        emoji: _s(j['emoji']),
        body: _s(j['body']),
        severity: _s(j['severity']),
        metric: _s(j['metric']),
      );
  final String title;
  final String emoji;
  final String body;

  /// good | info | warn
  final String severity;
  final String metric;
}

class Saving {
  const Saving({this.title = '', this.body = '', this.monthlySaving = 0});
  factory Saving.fromJson(Map<String, dynamic> j) =>
      Saving(title: _s(j['title']), body: _s(j['body']), monthlySaving: _n(j['monthly_saving']));
  final String title;
  final String body;
  final double monthlySaving;
}

class BudgetLine {
  const BudgetLine({this.category = '', this.current = 0, this.suggested = 0, this.reason = ''});
  factory BudgetLine.fromJson(Map<String, dynamic> j) => BudgetLine(
        category: _s(j['category']),
        current: _n(j['current']),
        suggested: _n(j['suggested']),
        reason: _s(j['reason']),
      );
  final String category;
  final double current;
  final double suggested;
  final String reason;
}

class Recat {
  const Recat({this.merchant = '', this.category = ''});
  factory Recat.fromJson(Map<String, dynamic> j) => Recat(merchant: _s(j['merchant']), category: _s(j['category']));
  final String merchant;
  final String category;
}

class Challenge {
  const Challenge({this.title = '', this.body = ''});
  factory Challenge.fromJson(Map<String, dynamic>? j) =>
      j == null ? const Challenge() : Challenge(title: _s(j['title']), body: _s(j['body']));
  final String title;
  final String body;
}

class Insights {
  const Insights({
    this.headline = '',
    this.summary = '',
    this.archetype = const Archetype(),
    this.healthScore = 0,
    this.healthReason = '',
    this.insights = const [],
    this.savings = const [],
    this.budget = const [],
    this.nextMonthEstimate = 0,
    this.forecastNote = '',
    this.funFacts = const [],
    this.challenge = const Challenge(),
    this.recategorizations = const [],
    this.model = '',
  });

  /// Tolerant: any missing field falls back to a default (like serde's `#[serde(default)]`).
  factory Insights.fromJson(Map<String, dynamic> j, {String model = ''}) => Insights(
        headline: _s(j['headline']),
        summary: _s(j['summary']),
        archetype: Archetype.fromJson(j['archetype'] is Map ? (j['archetype'] as Map).cast<String, dynamic>() : null),
        healthScore: _n(j['health_score']),
        healthReason: _s(j['health_reason']),
        insights: _list(j['insights']).map(Insight.fromJson).toList(),
        savings: _list(j['savings']).map(Saving.fromJson).toList(),
        budget: _list(j['budget']).map(BudgetLine.fromJson).toList(),
        nextMonthEstimate: _n(j['next_month_estimate']),
        forecastNote: _s(j['forecast_note']),
        funFacts: j['fun_facts'] is List ? (j['fun_facts'] as List).map(_s).toList() : const [],
        challenge: Challenge.fromJson(j['challenge'] is Map ? (j['challenge'] as Map).cast<String, dynamic>() : null),
        recategorizations: _list(j['recategorizations']).map(Recat.fromJson).toList(),
        model: model,
      );

  Map<String, dynamic> toJson() => {
        'headline': headline,
        'summary': summary,
        'archetype': {'title': archetype.title, 'emoji': archetype.emoji, 'description': archetype.description},
        'health_score': healthScore,
        'health_reason': healthReason,
        'insights': [
          for (final i in insights)
            {'title': i.title, 'emoji': i.emoji, 'body': i.body, 'severity': i.severity, 'metric': i.metric}
        ],
        'savings': [
          for (final s in savings) {'title': s.title, 'body': s.body, 'monthly_saving': s.monthlySaving}
        ],
        'budget': [
          for (final b in budget)
            {'category': b.category, 'current': b.current, 'suggested': b.suggested, 'reason': b.reason}
        ],
        'next_month_estimate': nextMonthEstimate,
        'forecast_note': forecastNote,
        'fun_facts': funFacts,
        'challenge': {'title': challenge.title, 'body': challenge.body},
        'recategorizations': [
          for (final r in recategorizations) {'merchant': r.merchant, 'category': r.category}
        ],
        'model': model,
      };

  final String headline;
  final String summary;
  final Archetype archetype;
  final double healthScore;
  final String healthReason;
  final List<Insight> insights;
  final List<Saving> savings;
  final List<BudgetLine> budget;
  final double nextMonthEstimate;
  final String forecastNote;
  final List<String> funFacts;
  final Challenge challenge;
  final List<Recat> recategorizations;

  /// the model that actually answered (may differ from the requested one after a fallback)
  final String model;
}

Map<String, dynamic> insightsSchema() {
  Map<String, dynamic> s(String d) => {'type': 'STRING', 'description': d};
  Map<String, dynamic> n(String d) => {'type': 'NUMBER', 'description': d};
  return {
    'type': 'OBJECT',
    'properties': {
      'headline': s('One punchy sentence (max 14 words) capturing the month'),
      'summary': s('2-3 sentence plain-English overview with specific numbers'),
      'archetype': {
        'type': 'OBJECT',
        'properties': {
          'title': s('Fun 2-4 word spender persona'),
          'emoji': s('a single emoji'),
          'description': s('1-2 sentences justifying the persona from the data'),
        },
        'required': ['title', 'emoji', 'description'],
      },
      'health_score': n('0-100 financial-habits score for this month'),
      'health_reason': s('one sentence explaining the score'),
      'insights': {
        'type': 'ARRAY',
        'items': {
          'type': 'OBJECT',
          'properties': {
            'title': s('max 6 words'),
            'emoji': s('single emoji'),
            'body': s('1-2 sentences, cite concrete numbers'),
            'severity': {
              'type': 'STRING',
              'enum': ['good', 'info', 'warn'],
            },
            'metric': s("short headline figure such as '₹2,170' or '38%'"),
          },
          'required': ['title', 'emoji', 'body', 'severity', 'metric'],
        },
      },
      'savings': {
        'type': 'ARRAY',
        'items': {
          'type': 'OBJECT',
          'properties': {
            'title': s('max 6 words'),
            'body': s('concrete, realistic suggestion'),
            'monthly_saving': n("estimated monthly saving in the data's currency"),
          },
          'required': ['title', 'body', 'monthly_saving'],
        },
      },
      'budget': {
        'type': 'ARRAY',
        'items': {
          'type': 'OBJECT',
          'properties': {
            'category': s('category name'),
            'current': n("this month's spend"),
            'suggested': n('suggested monthly budget'),
            'reason': s('under 12 words'),
          },
          'required': ['category', 'current', 'suggested', 'reason'],
        },
      },
      'next_month_estimate': n('expected total spend next month including fixed costs'),
      'forecast_note': s('one sentence on the assumptions behind the estimate'),
      'fun_facts': {
        'type': 'ARRAY',
        'items': {'type': 'STRING'},
      },
      'challenge': {
        'type': 'OBJECT',
        'properties': {
          'title': s('max 6 words'),
          'body': s('a specific, measurable 30-day challenge'),
        },
        'required': ['title', 'body'],
      },
      'recategorizations': {
        'type': 'ARRAY',
        'items': {
          'type': 'OBJECT',
          'properties': {
            'merchant': s('merchant name exactly as given in the unresolved list'),
            'category': {'type': 'STRING', 'enum': allCategories},
          },
          'required': ['merchant', 'category'],
        },
      },
    },
    'required': [
      'headline', 'summary', 'archetype', 'health_score', 'health_reason', 'insights', 'savings',
      'budget', 'next_month_estimate', 'forecast_note', 'fun_facts', 'challenge', 'recategorizations', //
    ],
  };
}

// ───────────────────────────── errors & response helpers ─────────────────────────────

class ApiError implements Exception {
  ApiError(this.status, this.message);

  /// HTTP status, or 0 for network / parsing problems
  final int status;
  final String message;

  String get text => status == 0 ? message : 'Gemini error $status: $message';

  /// True when the failure means "this model id can't be used" (retired, renamed, no access).
  bool get isModelProblem {
    if (status == 404) return true;
    final m = message.toLowerCase();
    return status == 400 &&
        m.contains('model') &&
        (m.contains('not found') || m.contains('not supported') || m.contains('no longer'));
  }

  @override
  String toString() => text;
}

String apiMessage(String raw) {
  try {
    final v = jsonDecode(raw);
    final m = v is Map ? (v['error'] is Map ? v['error']['message'] : null) : null;
    if (m is String) return m;
  } catch (_) {}
  return raw.length > 300 ? raw.substring(0, 300) : raw;
}

/// Pulls the answer text out of a generateContent response (skipping "thought" parts).
String extractText(String raw) {
  dynamic v;
  try {
    v = jsonDecode(raw);
  } catch (e) {
    throw 'Bad response from Gemini: $e';
  }
  if (v is Map) {
    final feedback = v['promptFeedback'];
    if (feedback is Map && feedback['blockReason'] is String) {
      throw 'Gemini blocked the request (${feedback['blockReason']}).';
    }
  }
  final cands = v is Map ? v['candidates'] : null;
  final parts = (cands is List && cands.isNotEmpty && cands[0] is Map && cands[0]['content'] is Map)
      ? cands[0]['content']['parts']
      : null;
  if (parts is! List) throw 'Gemini returned no content.';
  final text = parts
      .whereType<Map>()
      .where((p) => p['thought'] != true)
      .map((p) => p['text'])
      .whereType<String>()
      .join();
  if (text.trim().isEmpty) throw 'Gemini returned an empty answer.';
  return text;
}

String stripFences(String s) {
  var t = s.trim();
  if (t.startsWith('```json')) {
    t = t.substring(7);
  } else if (t.startsWith('```')) {
    t = t.substring(3);
  }
  if (t.endsWith('```')) t = t.substring(0, t.length - 3);
  return t.trim();
}
