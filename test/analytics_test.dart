import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spendscope/data/analytics.dart';

void main() {
  final sample = File('assets/data/sample.csv').readAsStringSync();

  test('parses the bundled sample file', () {
    final a = analyze(sample);
    expect(a.count, 108, reason: 'every data row should parse');
    expect(a.total, 30575.0);
    expect(a.flexTotal, 19075.0);
    expect(a.skippedRows, isEmpty, reason: '${a.skippedRows}');
    expect(a.period.start, '2026-11-01');
    expect(a.period.end, '2026-11-30');
    expect(a.period.days, 30);
    expect(a.fixedTotal, 11500.0); // rent is the single 11,500 expense

    // totals reconcile with the sum of categories, merchants, days and weeks
    final cat = a.categories.fold<double>(0, (s, c) => s + c.total);
    final mer = a.merchants.fold<double>(0, (s, c) => s + c.total);
    final day = a.daily.fold<double>(0, (s, c) => s + c.total);
    final wk = a.weeks.fold<double>(0, (s, c) => s + c.total);
    for (final v in [cat, mer, day, wk]) {
      expect((v - a.total).abs() < 0.5, isTrue, reason: '$v vs ${a.total}');
    }
    final hm = a.heatmap.expand((r) => r).fold<double>(0, (s, v) => s + v);
    expect((hm - a.flexTotal).abs() < 0.5, isTrue);
  });

  test('parses US-style dates and midnight', () {
    final a = analyze('amount,comment,commit_time\n10,tea,"11/30/26, 12:05 AM"\n20,tea,"11/30/26, 12:05 PM"\n');
    expect(a.expenses[0].hour, 0);
    expect(a.expenses[1].hour, 12);
    expect(a.expenses[0].date, '2026-11-30');
  });

  test('accepts the other documented date formats', () {
    for (final t in ['2026-11-05 14:30', '2026-11-05 14:30:59', '2026-11-05T14:30:00', '2026-11-05T14:30:00.123', '05-11-2026 14:30', '05/11/2026 14:30', '11/5/2026, 2:30 PM']) {
      final a = analyze('amount,comment,commit_time\n10,tea,"$t"\n');
      expect(a.expenses.single.date, '2026-11-05', reason: t);
      expect(a.expenses.single.time, '14:30', reason: t);
    }
    final d = analyze('amount,comment,commit_time\n10,tea,2026-11-05\n');
    expect(d.expenses.single.time, '12:00');
  });

  test('categorisation rules', () {
    expect(categorize('desi lane LIIT').category, 'Eating Out');
    expect(categorize('the calcutta bar').category, 'Nightlife');
    expect(categorize('business').category, 'Other', reason: "'bus' must not match inside 'business'");
    expect(categorize('swish').category, 'Food Delivery');
    expect(categorize('').merchant, 'Unlabeled');
    expect(categorize('apple music').category, 'Subscriptions');
  });

  test('overrides apply only to unresolved merchants', () {
    final a = analyze(sample, {'omega': 'Nightlife', 'zepto': 'Health'});
    final omega = a.expenses.firstWhere((e) => e.merchant == 'Omega');
    expect(omega.category, 'Nightlife');
    final z = a.expenses.firstWhere((e) => e.merchant == 'Zepto');
    expect(z.category, 'Quick Commerce');
  });

  test('bad rows are reported, not fatal', () {
    final a = analyze('amount,comment,commit_time\nabc,x,"11/1/26, 1:00 PM"\n5,y,nonsense\n7,z,"11/1/26, 1:00 PM"\n');
    expect(a.count, 1);
    expect(a.skippedRows.length, 2);
  });

  test('empty input is an error', () {
    expect(() => analyze('amount,comment,commit_time\n'), throwsA(isA<AnalyticsException>()));
  });

  test('csv reader handles quotes, escaped quotes, CRLF, BOM-less ragged rows', () {
    final rows = parseCsvRecords('a,b,c\r\n1,"x, y","he said ""hi"""\r\n\r\n2,z\r\n');
    expect(rows.length, 3);
    expect(rows[1], ['1', 'x, y', 'he said "hi"']);
    expect(rows[2], ['2', 'z']);
  });

  test('amount parsing strips currency symbols and separators', () {
    expect(parseAmount('₹1,250.50'), 1250.5);
    expect(parseAmount('abc'), isNull);
    expect(parseAmount(''), isNull);
  });

  group('real-world exports', () {
    test("the user's own export (narrow no-break space before AM/PM) parses fully", () {
      final bytes = File('test/fixtures/spends_nov_2026.csv').readAsBytesSync();
      expect(bytes.contains(0xAF), isTrue, reason: 'fixture should contain U+202F (E2 80 AF)');
      final a = analyze(decodeCsvBytes(bytes));
      expect(a.count, 108);
      expect(a.total, 30575.0);
      expect(a.skippedRows, isEmpty);
    });

    test('same file mis-decoded as Latin-1 still parses', () {
      final bytes = File('test/fixtures/spends_nov_2026.csv').readAsBytesSync();
      final a = analyze(latin1.decode(bytes));
      expect(a.count, 108);
    });

    test('UTF-16 with BOM, semicolons, a.m./p.m. and no-space AM', () {
      final utf16 = <int>[0xFF, 0xFE];
      for (final u in 'amount,comment,commit_time\n10,tea,"11/1/26, 1:05 PM"\n'.codeUnits) {
        utf16..add(u & 0xFF)..add(u >> 8);
      }
      expect(analyze(decodeCsvBytes(utf16)).count, 1);
      expect(analyze('amount;comment;commit_time\n10;tea;11/1/26, 1:05 PM\n').count, 1);
      expect(analyze('amount,comment,commit_time\n10,tea,"11/1/26, 1:05 p.m."\n').expenses.single.hour, 13);
      expect(analyze('amount,comment,commit_time\n10,tea,"11/1/26, 1:05PM"\n').expenses.single.hour, 13);
    });

    test('the error message says what was wrong', () {
      try {
        analyze('amount,comment,commit_time\n10,tea,someday\n');
        expect(true, isFalse);
      } on AnalyticsException catch (e) {
        expect(e.message.contains('time not understood'), isTrue, reason: e.message);
      }
    });
  });
}
