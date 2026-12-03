// Dependency-free helpers for choosing a Gemini model.
//
// Google retires model ids regularly, so the app never relies on one hard-coded name:
// when a model is rejected it asks the API which models the key can use and ranks them here.
// (Port of the original Rust `models.rs`.)

const List<String> _exclude = [
  'image', 'tts', 'embedding', 'aqa', 'live', 'audio', 'native', 'imagen', 'veo', 'robotics',
  'computer-use', 'learnlm', 'vision', 'guard', '-exp', //
];

/// "models/gemini-x" -> "gemini-x"
String bareModel(String id) {
  var s = id.trim();
  while (s.startsWith('models/')) {
    s = s.substring(7);
  }
  return s;
}

/// True for ordinary Gemini text models (not image/audio/embedding/live/experimental variants).
bool isTextModel(String id) {
  final s = bareModel(id).toLowerCase();
  return s.startsWith('gemini') && !_exclude.any(s.contains);
}

bool _isDigit(String c) => c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;

/// 'latest' aliases always point at the newest release, so they outrank any numbered version.
int versionOf(String id) {
  if (id.contains('latest')) return 900;
  final p = id.indexOf('gemini-');
  if (p < 0) return 0;
  final rest = id.substring(p + 7);
  final buf = StringBuffer();
  for (final ch in rest.split('')) {
    if (_isDigit(ch) || ch == '.') {
      buf.write(ch);
    } else {
      break;
    }
  }
  var num = buf.toString();
  while (num.endsWith('.')) {
    num = num.substring(0, num.length - 1);
  }
  final parts = num.split('.');
  final major = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 0;
  final minor = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
  return major * 100 + minor;
}

/// Flash is the sweet spot for this app (fast, cheap, good at structured JSON).
int _tier(String id) {
  if (id.contains('flash-lite')) return 10;
  if (id.contains('flash')) return 30;
  if (id.contains('pro')) return 20;
  return 5;
}

/// Higher is better. `null` means "not a usable text model".
int? modelScore(String id) {
  if (!isTextModel(id)) return null;
  final s = bareModel(id).toLowerCase();
  final stable = !(s.contains('preview') || s.contains('exp'));
  return _tier(s) * 100000 + versionOf(s) * 10 + (stable ? 1 : 0);
}

/// Usable models, best first, without the `models/` prefix and without duplicates.
List<String> rankModels(List<String> ids) {
  final v = <({int score, String id})>[];
  for (final i in ids) {
    final s = modelScore(i);
    if (s != null) v.add((score: s, id: bareModel(i)));
  }
  v.sort((a, b) {
    final c = b.score.compareTo(a.score);
    return c != 0 ? c : a.id.compareTo(b.id);
  });
  final out = <String>[];
  for (final e in v) {
    if (!out.contains(e.id)) out.add(e.id);
  }
  return out;
}

/// Best replacements for a model that just failed.
List<String> alternativeModels(String failed, List<String> available, int n) {
  final f = bareModel(failed).toLowerCase();
  return rankModels(available).where((m) => m.toLowerCase() != f).take(n).toList();
}
