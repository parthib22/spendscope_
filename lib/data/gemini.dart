// Gemini REST client: structured insights + free-form Q&A.
// The API key is supplied by the user at runtime and sent only to Google.
//
// Uses dart:io's HttpClient (no extra dependency). Works on Android and iOS.

import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'analytics.dart';
import 'gemini_parse.dart';
import 'model_ranking.dart';

export 'gemini_parse.dart' show Insights, Insight, Saving, BudgetLine, Archetype, Challenge, Recat;

const String _endpoint = 'https://generativelanguage.googleapis.com/v1beta/models';

class ModelEntry {
  const ModelEntry(this.id, this.name, this.description);
  final String id;
  final String name;
  final String description;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'description': description};
  factory ModelEntry.fromJson(Map<String, dynamic> j) =>
      ModelEntry('${j['id'] ?? ''}', '${j['name'] ?? ''}', '${j['description'] ?? ''}');
}

class ChatTurn {
  const ChatTurn(this.role, this.text);

  /// "user" | "model"
  final String role;
  final String text;
}

class InsightsResult {
  const InsightsResult(this.insights, this.overrides, this.modelUsed);
  final Insights insights;

  /// merchant (lower-case) -> category, to be fed back into `analyze`
  final Map<String, String> overrides;
  final String modelUsed;
}

class AskResult {
  const AskResult(this.text, this.modelUsed);
  final String text;
  final String modelUsed;
}

// ───────────────────────────── transport ─────────────────────────────

Future<({int status, String body})> _request(String method, Uri url, String apiKey, Object? jsonBody) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    final req = await client.openUrl(method, url).timeout(const Duration(seconds: 30));
    req.headers.set('x-goog-api-key', apiKey);
    if (jsonBody != null) {
      req.headers.contentType = ContentType.json;
      req.add(utf8.encode(jsonEncode(jsonBody)));
    }
    final resp = await req.close().timeout(const Duration(seconds: 90));
    final body = await resp.transform(utf8.decoder).join().timeout(const Duration(seconds: 90));
    return (status: resp.statusCode, body: body);
  } on TimeoutException {
    throw ApiError(0, 'Network error: the request timed out');
  } on SocketException catch (e) {
    throw ApiError(0, 'Network error: ${e.message}');
  } on HttpException catch (e) {
    throw ApiError(0, 'Network error: ${e.message}');
  } finally {
    client.close(force: true);
  }
}

/// One generateContent request (with a couple of retries for rate limits / overload).
Future<String> _sendGenerate(String apiKey, String model, Map<String, dynamic> body) async {
  final url = Uri.parse('$_endpoint/$model:generateContent');
  var last = ApiError(0, 'Request failed');
  for (var attempt = 0; attempt < 3; attempt++) {
    if (attempt > 0) await Future<void>.delayed(Duration(milliseconds: 900 * attempt));
    ({int status, String body}) r;
    try {
      r = await _request('POST', url, apiKey, body);
    } on ApiError catch (e) {
      last = e;
      continue;
    }
    if (r.status >= 200 && r.status < 300) {
      try {
        return extractText(r.body);
      } catch (e) {
        throw ApiError(0, '$e');
      }
    }
    last = ApiError(r.status, apiMessage(r.body));
    if (r.status != 429 && r.status != 500 && r.status != 503) break;
  }
  throw last;
}

/// Models this key can call for text generation, best first.
Future<List<ModelEntry>> _fetchModels(String apiKey) async {
  final out = <ModelEntry>[];
  String? token;
  for (var page = 0; page < 6; page++) {
    final uri = Uri.parse(_endpoint).replace(queryParameters: {
      'pageSize': '200',
      if (token != null) 'pageToken': token,
    });
    final r = await _request('GET', uri, apiKey, null);
    if (r.status < 200 || r.status >= 300) throw ApiError(r.status, apiMessage(r.body));
    dynamic v;
    try {
      v = jsonDecode(r.body);
    } catch (e) {
      throw ApiError(0, 'Bad model list: $e');
    }
    final models = v is Map ? v['models'] : null;
    if (models is List) {
      for (final m in models.whereType<Map>()) {
        final methods = m['supportedGenerationMethods'];
        final canGenerate = methods is List && methods.contains('generateContent');
        final id = bareModel('${m['name'] ?? ''}');
        if (!canGenerate || modelScore(id) == null || out.any((e) => e.id == id)) continue;
        final desc = '${m['description'] ?? ''}';
        out.add(ModelEntry(id, '${m['displayName'] ?? id}', desc.length > 140 ? desc.substring(0, 140) : desc));
      }
    }
    final next = v is Map ? v['nextPageToken'] : null;
    if (next is String && next.isNotEmpty) {
      token = next;
    } else {
      break;
    }
  }
  out.sort((a, b) => (modelScore(b.id) ?? 0).compareTo(modelScore(a.id) ?? 0));
  return out;
}

/// Public: list the models available to this key.
Future<List<ModelEntry>> listModels(String apiKey) async {
  if (apiKey.trim().isEmpty) throw 'Add your Gemini API key first.';
  try {
    return await _fetchModels(apiKey.trim());
  } on ApiError catch (e) {
    throw e.text;
  }
}

/// Calls Gemini and returns (answer, model actually used).
/// `model` may be a concrete id, a `-latest` alias, or "auto". If the model is retired or
/// unavailable, the key's model list is fetched and the best current alternatives are tried.
Future<({String text, String model})> _call(String apiKey, String model, Map<String, dynamic> body) async {
  final key = apiKey.trim();
  if (key.isEmpty) throw 'Add your Gemini API key in Settings first.';
  final wanted = bareModel(model);
  final queue = Queue<String>();
  var listed = false;

  try {
    if (wanted.isEmpty || wanted.toLowerCase() == 'auto') {
      final list = await _fetchModels(key);
      listed = true;
      queue.addAll(rankModels(list.map((m) => m.id).toList()).take(3));
      if (queue.isEmpty) throw 'No usable Gemini models are available for this API key.';
    } else {
      queue.add(wanted);
    }
  } on ApiError catch (e) {
    throw e.text;
  }

  var lastErr = '';
  var modelProblem = false;
  while (queue.isNotEmpty) {
    final m = queue.removeFirst();
    try {
      final text = await _sendGenerate(key, m, body);
      return (text: text, model: m);
    } on ApiError catch (e) {
      lastErr = e.text;
      modelProblem = e.isModelProblem;
      if (!modelProblem) break;
      if (!listed) {
        listed = true;
        try {
          final list = await _fetchModels(key);
          queue.addAll(alternativeModels(m, list.map((x) => x.id).toList(), 3));
        } catch (_) {}
      }
    }
  }
  if (modelProblem) lastErr += ' Pick a different model in Settings (or choose Auto).';
  throw lastErr;
}

// ───────────────────────────── public API ─────────────────────────────

Future<InsightsResult> generateInsights(Analytics a, String apiKey, String model, String currency) async {
  final data = compactForLlm(a, currency);
  final unresolved = a.unresolved.isEmpty ? '(none)' : a.unresolved.join(', ');
  final prompt = "You are a sharp, warm personal-finance analyst inside a mobile expense app. "
      "Analyse ONE person's spending data below and respond with JSON matching the schema.\n\n"
      "Rules:\n"
      "- Use ONLY the data provided. Never invent transactions, merchants or numbers; every figure you quote must come from or be directly computed from the data.\n"
      "- Write money as $currency with thousands separators.\n"
      "- Rent is a fixed cost; focus behavioural insights on flexible spend.\n"
      "- Be specific (merchants, days, hours, counts), friendly, a little witty, never preachy or shaming.\n"
      "- 6 to 8 insights mixing good news, patterns and warnings. 3 to 4 savings ideas with realistic monthly savings. "
      "A budget line for each flexible category with meaningful spend. 3 fun facts.\n"
      "- Merchants with unclear category (assign the best-fitting category from the enum, or 'Other' if truly unknowable): $unresolved\n"
      "- health_score: judge habits (impulse/small-ticket frequency, delivery reliance, late-night spending, no-spend days), not income, which is unknown.\n\n"
      "DATA:\n$data";
  final body = {
    'contents': [
      {
        'role': 'user',
        'parts': [
          {'text': prompt}
        ]
      }
    ],
    'generationConfig': {
      'temperature': 0.7,
      'responseMimeType': 'application/json',
      'responseSchema': insightsSchema(),
    },
  };
  final r = await _call(apiKey, model, body);
  final Insights insights;
  try {
    final j = jsonDecode(stripFences(r.text));
    insights = Insights.fromJson((j as Map).cast<String, dynamic>(), model: r.model);
  } catch (e) {
    throw "Could not read Gemini's structured answer: $e";
  }
  final overrides = <String, String>{
    for (final x in insights.recategorizations)
      if (allCategories.contains(x.category) && x.category != 'Other') x.merchant.toLowerCase(): x.category,
  };
  return InsightsResult(insights, overrides, r.model);
}

Future<AskResult> ask(Analytics a, String apiKey, String model, String currency, List<ChatTurn> history, String question) async {
  final data = compactForLlm(a, currency);
  final system = "You answer questions about one person's expense data. Use ONLY the data below; "
      "if the answer is not in the data, say so. Do the arithmetic carefully. "
      "Keep answers under 120 words, friendly, with specific figures in $currency. "
      "Plain text, no markdown headings.\n\nDATA:\n$data";
  final recent = history.length > 10 ? history.sublist(history.length - 10) : history;
  final contents = <Map<String, dynamic>>[
    for (final t in recent)
      {
        'role': t.role == 'user' ? 'user' : 'model',
        'parts': [
          {'text': t.text}
        ]
      },
    {
      'role': 'user',
      'parts': [
        {'text': question}
      ]
    },
  ];
  final body = {
    'systemInstruction': {
      'parts': [
        {'text': system}
      ]
    },
    'contents': contents,
    'generationConfig': {'temperature': 0.4},
  };
  final r = await _call(apiKey, model, body);
  return AskResult(r.text, r.model);
}
