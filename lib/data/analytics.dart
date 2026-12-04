// Pure-Dart analytics core: CSV parsing, merchant normalisation, categorisation and
// every aggregate the UI draws. No Flutter imports, so it is fast to unit-test.
//
// This is a line-by-line port of the original Rust `analytics.rs`.

import 'dart:convert';
import 'dart:math' as math;

// ───────────────────────────── types ─────────────────────────────

class AnalyticsException implements Exception {
  AnalyticsException(this.message);
  final String message;
  @override
  String toString() => message;
}

class Expense {
  const Expense({
    required this.amount,
    required this.note,
    required this.merchant,
    required this.category,
    required this.date,
    required this.time,
    required this.hour,
    required this.weekday,
  });

  final double amount;
  final String note;
  final String merchant;
  final String category;

  /// yyyy-mm-dd
  final String date;

  /// HH:MM (24h)
  final String time;
  final int hour;

  /// 0 = Monday … 6 = Sunday
  final int weekday;
}

class CatStat {
  const CatStat(this.name, this.total, this.count, this.share, this.avg);
  final String name;
  final double total;
  final int count;
  final double share;
  final double avg;
}

class MerchantStat {
  const MerchantStat(this.name, this.category, this.total, this.count, this.avg);
  final String name;
  final String category;
  final double total;
  final int count;
  final double avg;
}

class DayStat {
  DayStat(this.date, this.weekday);
  final String date;
  final int weekday;
  double total = 0;

  /// total excluding fixed costs such as rent
  double flex = 0;
  int count = 0;
}

class WeekStat {
  WeekStat(this.label);
  final String label;
  double total = 0;
  double flex = 0;
  int count = 0;
}

class Period {
  const Period(this.start, this.end, this.days);
  final String start;
  final String end;
  final int days;
}

class Highlights {
  const Highlights({
    required this.lateNightTotal,
    required this.lateNightCount,
    required this.smallTicketCount,
    required this.smallTicketTotal,
    required this.smallTicketThreshold,
    required this.quickCommerceTotal,
    required this.quickCommerceCount,
    required this.deliveryTotal,
    required this.deliveryCount,
    required this.noSpendDays,
    required this.longestNoSpendStreak,
    required this.busiestDay,
    required this.busiestDayTotal,
    required this.priciestWeekday,
    required this.weekdayFlexPerDay,
    required this.weekendFlexPerDay,
    required this.peakHour,
    required this.runRateMonth,
    required this.topFlexCategory,
    required this.sameMinuteBatches,
  });

  final double lateNightTotal;
  final int lateNightCount;
  final int smallTicketCount;
  final double smallTicketTotal;
  final double smallTicketThreshold;
  final double quickCommerceTotal;
  final int quickCommerceCount;
  final double deliveryTotal;
  final int deliveryCount;
  final int noSpendDays;
  final int longestNoSpendStreak;
  final String busiestDay;
  final double busiestDayTotal;
  final int priciestWeekday;
  final double weekdayFlexPerDay;
  final double weekendFlexPerDay;
  final int peakHour;
  final double runRateMonth;
  final String topFlexCategory;
  final int sameMinuteBatches;
}

class Analytics {
  const Analytics({
    required this.period,
    required this.total,
    required this.fixedTotal,
    required this.flexTotal,
    required this.count,
    required this.avgPerDay,
    required this.flexAvgPerDay,
    required this.avgTxn,
    required this.medianTxn,
    required this.maxTxn,
    required this.categories,
    required this.merchants,
    required this.daily,
    required this.weekdayTotals,
    required this.weekdayCounts,
    required this.hourTotals,
    required this.hourCounts,
    required this.heatmap,
    required this.weeks,
    required this.topExpenses,
    required this.highlights,
    required this.expenses,
    required this.unresolved,
    required this.skippedRows,
  });

  final Period period;
  final double total;
  final double fixedTotal;
  final double flexTotal;
  final int count;
  final double avgPerDay;
  final double flexAvgPerDay;
  final double avgTxn;
  final double medianTxn;
  final double maxTxn;
  final List<CatStat> categories;
  final List<MerchantStat> merchants;
  final List<DayStat> daily;
  final List<double> weekdayTotals;
  final List<int> weekdayCounts;
  final List<double> hourTotals;
  final List<int> hourCounts;

  /// 7 (Mon..Sun) × 24 (hour) spend grid, excluding fixed costs
  final List<List<double>> heatmap;
  final List<WeekStat> weeks;
  final List<Expense> topExpenses;
  final Highlights highlights;
  final List<Expense> expenses;

  /// merchants whose category could not be decided by the rules
  final List<String> unresolved;
  final List<String> skippedRows;
}

// ─────────────────────────── categorisation ───────────────────────────

const List<String> fixedCategories = ['Rent'];

const List<String> allCategories = [
  'Rent',
  'Quick Commerce',
  'Food Delivery',
  'Eating Out',
  'Nightlife',
  'Tea & Snacks',
  'Groceries',
  'Transport',
  'Shopping',
  'Subscriptions',
  'Entertainment',
  'Personal Care',
  'Health',
  'Bills & Utilities',
  'Travel',
  'Other',
];

class _Rule {
  const _Rule(this.keys, this.merchant, this.category);
  final List<String> keys;

  /// null => title-case the note
  final String? merchant;
  final String category;
}

const List<_Rule> _rules = [
  _Rule(['rent'], 'Rent', 'Rent'),
  _Rule(['zepto'], 'Zepto', 'Quick Commerce'),
  _Rule(['blinkit'], 'Blinkit', 'Quick Commerce'),
  _Rule(['instamart'], 'Instamart', 'Quick Commerce'),
  _Rule(['bigbasket', 'bb now'], 'BigBasket', 'Quick Commerce'),
  _Rule(['zomato'], 'Zomato', 'Food Delivery'),
  _Rule(['swiggy'], 'Swiggy', 'Food Delivery'),
  _Rule(['swish'], 'Swish', 'Food Delivery'),
  _Rule(['eatsure', 'box8', 'dominos', "domino's"], null, 'Food Delivery'),
  _Rule(['desi lane'], 'Desi Lane', 'Eating Out'),
  _Rule(['bistro'], 'Bistro', 'Eating Out'),
  _Rule(['meals', 'meal', 'lunch', 'dinner', 'breakfast', 'restaurant', 'cafe', 'canteen'], 'Meals', 'Eating Out'),
  _Rule(['bar', 'pub', 'brewery', 'club', 'beer', 'whisky', 'liquor'], null, 'Nightlife'),
  _Rule(['tea', 'chai', 'snacks', 'snack', 'pepsi', 'coke', 'chocolate', 'coffee', 'juice', 'biscuit', 'chips', 'samosa'], null, 'Tea & Snacks'),
  _Rule(['eggs', 'egg', 'fruits', 'fruit', 'vegetables', 'veggies', 'milk', 'grocery', 'groceries', 'kirana'], null, 'Groceries'),
  _Rule(['uber', 'ola', 'rapido', 'bus', 'metro', 'auto', 'cab', 'fuel', 'petrol', 'diesel', 'parking', 'toll'], null, 'Transport'),
  _Rule(['flight', 'train', 'irctc', 'hotel', 'airbnb', 'makemytrip'], null, 'Travel'),
  _Rule(['amazon', 'flipkart', 'myntra', 'ajio', 'meesho', 'nykaa'], null, 'Shopping'),
  _Rule(['apple music', 'youtube premium', 'netflix', 'spotify', 'prime', 'hotstar', 'icloud', 'chatgpt', 'subscription'], null, 'Subscriptions'),
  _Rule(['movie', 'cinema', 'pvr', 'inox', 'bookmyshow', 'concert', 'game'], null, 'Entertainment'),
  _Rule(['haircut', 'salon', 'spa', 'grooming', 'barber'], null, 'Personal Care'),
  _Rule(['pharmacy', 'medicine', 'doctor', 'clinic', 'hospital', 'gym', 'apollo'], null, 'Health'),
  _Rule(['electricity', 'wifi', 'broadband', 'recharge', 'gas', 'water', 'bill', 'jio', 'airtel'], null, 'Bills & Utilities'),
];

String titleCase(String s) {
  return s
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .map((w) => w.substring(0, 1).toUpperCase() + w.substring(1).toLowerCase())
      .join(' ');
}

final RegExp _tokenSplit = RegExp(r"[^\p{L}\p{N}']+", unicode: true);

Set<String> _tokens(String note) {
  return note.toLowerCase().split(_tokenSplit).where((t) => t.isNotEmpty).toSet();
}

/// Returns (merchant, category).
({String merchant, String category}) categorize(String note) {
  final clean = note.trim();
  if (clean.isEmpty) return (merchant: 'Unlabeled', category: 'Other');
  final lower = clean.toLowerCase();
  final toks = _tokens(clean);
  for (final rule in _rules) {
    final hit = rule.keys.any((k) => k.contains(' ') ? lower.contains(k) : toks.contains(k));
    if (hit) {
      return (merchant: rule.merchant ?? titleCase(clean), category: rule.category);
    }
  }
  return (merchant: titleCase(clean), category: 'Other');
}

// ───────────────────────────── parsing ─────────────────────────────

class _RawRow {
  _RawRow(this.amount, this.note, this.at);
  final double amount;
  final String note;
  final DateTime at; // always UTC, used as a plain "wall clock" value
}

DateTime? _mk(int y, int mo, int d, int h, int mi) {
  if (mo < 1 || mo > 12 || d < 1 || d > 31 || h < 0 || h > 23 || mi < 0 || mi > 59) return null;
  final t = DateTime.utc(y, mo, d, h, mi);
  // reject things like Feb 30 (Dart silently rolls them over)
  if (t.year != y || t.month != mo || t.day != d) return null;
  return t;
}

int _year(String s) {
  final y = int.parse(s);
  if (s.length == 4) return y;
  return y < 69 ? 2000 + y : 1900 + y; // same pivot as chrono's %y
}

final RegExp _usAmPm = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{2}|\d{4}),?\s+(\d{1,2}):(\d{2})\s*([AaPp])\.?[Mm]\.?$');
final RegExp _iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})[T ](\d{1,2}):(\d{2})(?::(\d{2})(?:\.\d+)?)?$');
final RegExp _dmy = RegExp(r'^(\d{1,2})[-/](\d{1,2})[-/](\d{4})\s+(\d{1,2}):(\d{2})$');
final RegExp _isoDate = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$');
final RegExp _usDate = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{2}|\d{4})$');

DateTime? parseTime(String raw) {
  final s = raw.trim();
  var m = _usAmPm.firstMatch(s);
  if (m != null) {
    var h = int.parse(m.group(4)!);
    if (h < 1 || h > 12) return null;
    final pm = m.group(6)!.toLowerCase() == 'p';
    h = h % 12 + (pm ? 12 : 0);
    return _mk(_year(m.group(3)!), int.parse(m.group(1)!), int.parse(m.group(2)!), h, int.parse(m.group(5)!));
  }
  m = _iso.firstMatch(s);
  if (m != null) {
    return _mk(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!), int.parse(m.group(4)!), int.parse(m.group(5)!));
  }
  m = _dmy.firstMatch(s);
  if (m != null) {
    return _mk(int.parse(m.group(3)!), int.parse(m.group(2)!), int.parse(m.group(1)!), int.parse(m.group(4)!), int.parse(m.group(5)!));
  }
  // date only → noon
  m = _isoDate.firstMatch(s);
  if (m != null) {
    return _mk(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!), 12, 0);
  }
  m = _usDate.firstMatch(s);
  if (m != null) {
    return _mk(_year(m.group(3)!), int.parse(m.group(1)!), int.parse(m.group(2)!), 12, 0);
  }
  return null;
}

double? parseAmount(String s) {
  final cleaned = s.split('').where((c) => (c.compareTo('0') >= 0 && c.compareTo('9') <= 0 && c.length == 1) || c == '.' || c == '-').join();
  return double.tryParse(cleaned);
}

/// Minimal RFC-4180 reader: quoted fields, "" escapes, CRLF/LF, ragged rows.
List<List<String>> parseCsvRecords(String text, {String delimiter = ','}) {
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var inQuotes = false;
  var fieldStarted = false;
  final n = text.length;

  void endField() {
    row.add(field.toString().trim());
    field.clear();
    fieldStarted = false;
  }

  void endRow() {
    endField();
    // a blank line is not a record
    if (!(row.length == 1 && row[0].isEmpty)) rows.add(row);
    row = <String>[];
  }

  for (var i = 0; i < n; i++) {
    final c = text[i];
    if (inQuotes) {
      if (c == '"') {
        if (i + 1 < n && text[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        field.write(c);
      }
    } else if (c == '"' && !fieldStarted) {
      inQuotes = true;
      fieldStarted = true;
    } else if (c == delimiter) {
      endField();
    } else if (c == '\n') {
      endRow();
    } else if (c == '\r') {
      if (i + 1 < n && text[i + 1] == '\n') i++;
      endRow();
    } else {
      if (c.trim().isNotEmpty) fieldStarted = true;
      field.write(c);
    }
  }
  if (field.isNotEmpty || row.isNotEmpty) endRow();
  return rows;
}

int? _findCol(List<String> headers, List<String> names) {
  final i = headers.indexWhere(names.contains);
  return i < 0 ? null : i;
}

({List<_RawRow> rows, List<String> skipped}) _parseCsv(String input) {
  final text = normalizeCsvText(input);
  final records = parseCsvRecords(text, delimiter: _detectDelimiter(text));
  if (records.isEmpty) {
    throw AnalyticsException('Could not read CSV header: file is empty');
  }
  final headers = records.first.map((h) => h.trim().toLowerCase()).toList();
  final a = _findCol(headers, ['amount', 'amt', 'price', 'value', 'spent', 'debit']) ?? 0;
  final c = _findCol(headers, ['comment', 'note', 'notes', 'description', 'merchant', 'title', 'name', 'memo', 'category']) ?? 1;
  final t = _findCol(headers, ['commit_time', 'commit time', 'time', 'date', 'datetime', 'timestamp', 'created_at', 'when', 'transaction date', 'transaction_date']) ?? 2;

  final rows = <_RawRow>[];
  final skipped = <String>[];
  for (var i = 1; i < records.length; i++) {
    final rec = records[i];
    final line = i + 1;
    if (rec.every((f) => f.isEmpty)) continue;
    String? get(int k) => k < rec.length ? rec[k] : null;

    final amtRaw = get(a);
    final amount = amtRaw == null ? null : parseAmount(amtRaw);
    if (amount == null) {
      skipped.add('line $line: amount missing or invalid');
      continue;
    }
    if (amount <= 0) {
      skipped.add('line $line: amount is not positive');
      continue;
    }
    final timeRaw = get(t);
    final at = timeRaw == null ? null : parseTime(timeRaw);
    if (at == null) {
      skipped.add('line $line: time not understood ("${timeRaw ?? ''}")');
      continue;
    }
    rows.add(_RawRow(amount, get(c) ?? '', at));
  }
  if (rows.isEmpty) {
    final why = skipped.take(2).join('; ');
    throw AnalyticsException('No valid rows found. Expected columns: amount, comment, commit_time.'
        '${why.isEmpty ? '' : ' First problems: $why.'}');
  }
  return (rows: rows, skipped: skipped);
}

// ───────────────────────── input hardening ─────────────────────────

/// Decodes the raw bytes of a picked file: UTF-8 (with or without BOM), UTF-16 (with BOM),
/// and as a last resort Latin-1, so a differently-encoded export never turns into garbage.
String decodeCsvBytes(List<int> b) {
  if (b.length >= 2 && b[0] == 0xFF && b[1] == 0xFE) {
    return String.fromCharCodes([for (var i = 2; i + 1 < b.length; i += 2) b[i] | (b[i + 1] << 8)]);
  }
  if (b.length >= 2 && b[0] == 0xFE && b[1] == 0xFF) {
    return String.fromCharCodes([for (var i = 2; i + 1 < b.length; i += 2) (b[i] << 8) | b[i + 1]]);
  }
  final start = (b.length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) ? 3 : 0;
  final body = start == 0 ? b : b.sublist(start);
  try {
    return utf8.decode(body);
  } on FormatException {
    return latin1.decode(body);
  }
}

final RegExp _timeJunk = RegExp(r'(\d{1,2}:\d{2}(?::\d{2})?)[^\x00-\x7F\s]*\s*([AaPp])\.?[Mm]\.?(?![A-Za-z])');
final RegExp _oddSpaces = RegExp('[\u00A0\u1680\u2000-\u200B\u202F\u205F\u3000\uFEFF]');

/// Cleans up what real-world exports contain: a BOM, the "narrow no-break space" that Google/Android
/// put before AM/PM (U+202F), and that same character when a file was mis-decoded as Latin-1.
String normalizeCsvText(String t) {
  if (t.startsWith('\uFEFF')) t = t.substring(1);
  t = t.replaceAllMapped(_timeJunk, (m) => '${m[1]} ${m[2]!.toUpperCase()}M');
  return t.replaceAll(_oddSpaces, ' ');
}

String _detectDelimiter(String text) {
  final nl = text.indexOf('\n');
  final head = nl < 0 ? text : text.substring(0, nl);
  int n(String c) => c.allMatches(head).length;
  final counts = {',': n(','), ';': n(';'), '\t': n('\t')};
  var best = ',';
  counts.forEach((k, v) {
    if (v > counts[best]!) best = k;
  });
  return best;
}

// ───────────────────────────── analytics ─────────────────────────────

double _r2(double x) => (x * 100).roundToDouble() / 100;

String _two(int n) => n.toString().padLeft(2, '0');
String isoDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';
DateTime parseIsoDate(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]);
}

const List<String> _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Descending sort that keeps the original order for ties (Rust's sort_by is stable, Dart's is not).
List<T> _sortedDesc<T>(Iterable<T> items, double Function(T) key) {
  final decorated = items.toList().asMap().entries.toList();
  decorated.sort((x, y) {
    final c = key(y.value).compareTo(key(x.value));
    return c != 0 ? c : x.key.compareTo(y.key);
  });
  return decorated.map((e) => e.value).toList();
}

/// Index of the LAST maximum (matches Rust's `Iterator::max_by`).
int _argMaxLast(List<double> v) {
  var best = 0;
  for (var i = 1; i < v.length; i++) {
    if (v[i] >= v[best]) best = i;
  }
  return best;
}

Analytics analyze(String csvText, [Map<String, String> overrides = const {}]) {
  final parsed = _parseCsv(csvText);
  final rows = parsed.rows;
  final skippedRows = parsed.skipped;

  var expenses = <Expense>[];
  for (final r in rows) {
    final cm = categorize(r.note);
    var category = cm.category;
    if (category == 'Other') {
      final o = overrides[cm.merchant.toLowerCase()];
      if (o != null && allCategories.contains(o)) category = o;
    }
    expenses.add(Expense(
      amount: r.amount,
      note: r.note,
      merchant: cm.merchant,
      category: category,
      date: isoDate(r.at),
      time: '${_two(r.at.hour)}:${_two(r.at.minute)}',
      hour: r.at.hour,
      weekday: r.at.weekday - 1,
    ));
  }
  // sort by (date, time), keeping file order for ties
  final byTime = expenses.asMap().entries.toList()
    ..sort((x, y) {
      final c = '${x.value.date} ${x.value.time}'.compareTo('${y.value.date} ${y.value.time}');
      return c != 0 ? c : x.key.compareTo(y.key);
    });
  expenses = byTime.map((e) => e.value).toList();

  bool isFixed(String c) => fixedCategories.contains(c);

  final start = parseIsoDate(expenses.first.date);
  final end = parseIsoDate(expenses.last.date);
  final days = end.difference(start).inDays + 1;

  final total = expenses.fold<double>(0, (s, e) => s + e.amount);
  final fixedTotal = expenses.where((e) => isFixed(e.category)).fold<double>(0, (s, e) => s + e.amount);
  final flexTotal = total - fixedTotal;
  final count = expenses.length;

  final amounts = expenses.map((e) => e.amount).toList()..sort();
  final medianTxn = amounts.length % 2 == 1
      ? amounts[amounts.length ~/ 2]
      : (amounts[amounts.length ~/ 2 - 1] + amounts[amounts.length ~/ 2]) / 2.0;
  final maxTxn = amounts.last;

  // categories (alphabetical first, then a stable sort by total, like the Rust BTreeMap version)
  final catMap = <String, List<num>>{};
  for (final e in expenses) {
    final s = catMap.putIfAbsent(e.category, () => [0.0, 0]);
    s[0] = s[0].toDouble() + e.amount;
    s[1] = s[1].toInt() + 1;
  }
  final catNames = catMap.keys.toList()..sort();
  final categories = _sortedDesc<CatStat>(
    catNames.map((n) {
      final t = catMap[n]![0].toDouble();
      final c = catMap[n]![1].toInt();
      return CatStat(n, _r2(t), c, t / total, _r2(t / c));
    }),
    (c) => c.total,
  );

  // merchants
  final mMap = <String, ({String category, double total, int count})>{};
  for (final e in expenses) {
    final cur = mMap[e.merchant];
    mMap[e.merchant] = cur == null
        ? (category: e.category, total: e.amount, count: 1)
        : (category: cur.category, total: cur.total + e.amount, count: cur.count + 1);
  }
  final mNames = mMap.keys.toList()..sort();
  final merchants = _sortedDesc<MerchantStat>(
    mNames.map((n) {
      final s = mMap[n]!;
      return MerchantStat(n, s.category, _r2(s.total), s.count, _r2(s.total / s.count));
    }),
    (m) => m.total,
  );

  // daily (full range, zero days included)
  final daily = List<DayStat>.generate(days, (i) {
    final d = start.add(Duration(days: i));
    return DayStat(isoDate(d), d.weekday - 1);
  });
  int idxOf(String date) => parseIsoDate(date).difference(start).inDays;
  for (final e in expenses) {
    final d = daily[idxOf(e.date)];
    d.total += e.amount;
    if (!isFixed(e.category)) d.flex += e.amount;
    d.count += 1;
  }
  for (final d in daily) {
    d.total = _r2(d.total);
    d.flex = _r2(d.flex);
  }

  // weekday / hour / heatmap (flex only so rent does not drown the pattern)
  final weekdayTotals = List<double>.filled(7, 0);
  final weekdayCounts = List<int>.filled(7, 0);
  final hourTotals = List<double>.filled(24, 0);
  final hourCounts = List<int>.filled(24, 0);
  final heatmap = List.generate(7, (_) => List<double>.filled(24, 0));
  for (final e in expenses.where((e) => !isFixed(e.category))) {
    weekdayTotals[e.weekday] += e.amount;
    weekdayCounts[e.weekday] += 1;
    hourTotals[e.hour] += e.amount;
    hourCounts[e.hour] += 1;
    heatmap[e.weekday][e.hour] += e.amount;
  }

  // weeks (7-day buckets from the first day)
  final nWeeks = (days + 6) ~/ 7;
  final weeks = List<WeekStat>.generate(nWeeks, (w) {
    final s = start.add(Duration(days: w * 7));
    var e = s.add(const Duration(days: 6));
    if (e.isAfter(end)) e = end;
    return WeekStat('${_mon[s.month - 1]} ${s.day} – ${_mon[e.month - 1]} ${e.day}');
  });
  for (final e in expenses) {
    final w = weeks[idxOf(e.date) ~/ 7];
    w.total += e.amount;
    if (!isFixed(e.category)) w.flex += e.amount;
    w.count += 1;
  }
  for (final w in weeks) {
    w.total = _r2(w.total);
    w.flex = _r2(w.flex);
  }

  // top expenses
  final topExpenses = _sortedDesc<Expense>(expenses, (e) => e.amount).take(8).toList();

  // highlights
  final late = expenses.where((e) => e.hour < 5).toList();
  const smallTh = 100.0;
  final small = expenses.where((e) => e.amount < smallTh).toList();
  ({double total, int n}) sumCat(String name) {
    var t = 0.0;
    var n = 0;
    for (final e in expenses.where((e) => e.category == name)) {
      t += e.amount;
      n++;
    }
    return (total: t, n: n);
  }

  final qc = sumCat('Quick Commerce');
  final fd = sumCat('Food Delivery');

  final noSpendDays = daily.where((d) => d.count == 0).length;
  var longest = 0;
  var cur = 0;
  for (final d in daily) {
    if (d.count == 0) {
      cur++;
      longest = math.max(longest, cur);
    } else {
      cur = 0;
    }
  }
  final busiest = daily[_argMaxLast(daily.map((d) => d.flex).toList())];
  final priciestWeekday = _argMaxLast(weekdayTotals);
  var wdSum = 0.0, weSum = 0.0;
  var wdDays = 0, weDays = 0;
  for (final d in daily) {
    if (d.weekday >= 5) {
      weSum += d.flex;
      weDays++;
    } else {
      wdSum += d.flex;
      wdDays++;
    }
  }
  final peakHour = _argMaxLast(hourTotals);
  final topFlexCategory = categories.firstWhere((c) => !isFixed(c.name), orElse: () => const CatStat('', 0, 0, 0, 0)).name;

  // purchases logged in the same minute (batch-logging)
  final minuteGroups = <String, int>{};
  for (final e in expenses) {
    final k = '${e.date} ${e.time}';
    minuteGroups[k] = (minuteGroups[k] ?? 0) + 1;
  }
  final sameMinuteBatches = minuteGroups.values.where((n) => n > 1).length;

  final highlights = Highlights(
    lateNightTotal: _r2(late.fold(0.0, (s, e) => s + e.amount)),
    lateNightCount: late.length,
    smallTicketCount: small.length,
    smallTicketTotal: _r2(small.fold(0.0, (s, e) => s + e.amount)),
    smallTicketThreshold: smallTh,
    quickCommerceTotal: _r2(qc.total),
    quickCommerceCount: qc.n,
    deliveryTotal: _r2(fd.total),
    deliveryCount: fd.n,
    noSpendDays: noSpendDays,
    longestNoSpendStreak: longest,
    busiestDay: busiest.date,
    busiestDayTotal: busiest.flex,
    priciestWeekday: priciestWeekday,
    weekdayFlexPerDay: _r2(wdSum / math.max(1, wdDays)),
    weekendFlexPerDay: _r2(weSum / math.max(1, weDays)),
    peakHour: peakHour,
    runRateMonth: _r2(fixedTotal + flexTotal / days * 30.0),
    topFlexCategory: topFlexCategory,
    sameMinuteBatches: sameMinuteBatches,
  );

  final seen = <String>{};
  final unresolved = expenses
      .where((e) => e.category == 'Other')
      .where((e) => seen.add(e.merchant.toLowerCase()))
      .map((e) => e.merchant)
      .toList();

  return Analytics(
    period: Period(isoDate(start), isoDate(end), days),
    total: _r2(total),
    fixedTotal: _r2(fixedTotal),
    flexTotal: _r2(flexTotal),
    count: count,
    avgPerDay: _r2(total / days),
    flexAvgPerDay: _r2(flexTotal / days),
    avgTxn: _r2(total / count),
    medianTxn: _r2(medianTxn),
    maxTxn: _r2(maxTxn),
    categories: categories,
    merchants: merchants,
    daily: daily,
    weekdayTotals: weekdayTotals.map(_r2).toList(),
    weekdayCounts: weekdayCounts,
    hourTotals: hourTotals.map(_r2).toList(),
    hourCounts: hourCounts,
    heatmap: heatmap.map((r) => r.map(_r2).toList()).toList(),
    weeks: weeks,
    topExpenses: topExpenses,
    highlights: highlights,
    expenses: expenses,
    unresolved: unresolved,
    skippedRows: skippedRows,
  );
}

/// Compact plain-text rendering of the analytics for LLM prompts.
String compactForLlm(Analytics a, String currency) {
  String f0(double v) => v.toStringAsFixed(0);
  final s = StringBuffer();
  s.writeln('Period ${a.period.start} to ${a.period.end} (${a.period.days} days). Currency $currency.');
  s.writeln('Total ${f0(a.total)} over ${a.count} transactions. Fixed costs (rent) ${f0(a.fixedTotal)}; '
      'flexible spend ${f0(a.flexTotal)} (${f0(a.flexAvgPerDay)}/day). '
      'Median transaction ${f0(a.medianTxn)}, largest ${f0(a.maxTxn)}.');
  s.writeln('Categories (total, count):');
  for (final c in a.categories) {
    s.writeln('- ${c.name}: ${f0(c.total)} (${c.count} txns, ${(c.share * 100).toStringAsFixed(1)}%)');
  }
  final h = a.highlights;
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  s.writeln('Late-night (00:00-04:59) spend: ${f0(h.lateNightTotal)} in ${h.lateNightCount} txns. '
      'Purchases under ${f0(h.smallTicketThreshold)}: ${h.smallTicketCount} txns totalling ${f0(h.smallTicketTotal)}. '
      'No-spend days: ${h.noSpendDays} (longest streak ${h.longestNoSpendStreak}). '
      'Busiest day ${h.busiestDay} (${f0(h.busiestDayTotal)} flexible). '
      'Weekday flexible/day ${f0(h.weekdayFlexPerDay)} vs weekend ${f0(h.weekendFlexPerDay)}. '
      'Priciest weekday ${days[h.priciestWeekday]}. Peak hour ${h.peakHour}:00. '
      'Run-rate for 30 days incl. rent: ${f0(h.runRateMonth)}.');
  s.writeln('Weekly flexible spend:');
  for (final w in a.weeks) {
    s.writeln('- ${w.label}: ${f0(w.flex)} (${w.count} txns)');
  }
  s.writeln('Top merchants:');
  for (final m in a.merchants.take(10)) {
    s.writeln('- ${m.name} [${m.category}]: ${f0(m.total)} (${m.count}x, avg ${f0(m.avg)})');
  }
  s.writeln('All transactions (date time amount merchant/category):');
  for (final e in a.expenses) {
    s.writeln('${e.date} ${e.time} ${f0(e.amount)} ${e.merchant} / ${e.category}');
  }
  return s.toString();
}
