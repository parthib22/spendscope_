import 'package:flutter_test/flutter_test.dart';
import 'package:spendscope/data/gemini_parse.dart';
import 'package:spendscope/data/model_ranking.dart';

void main() {
  test('picks newest stable flash', () {
    final r = rankModels([
      'models/gemini-2.5-flash',
      'models/gemini-3.8-flash',
      'models/gemini-3.8-pro',
      'models/gemini-3.8-flash-image',
      'models/gemini-3.8-flash-preview-0901',
      'models/gemini-2.5-flash-lite',
      'models/text-embedding-004',
      'models/gemma-3-27b-it',
      'models/gemini-2.0-flash-live-001',
      'models/gemini-exp-1206',
    ]);
    expect(r[0], 'gemini-3.8-flash');
    expect(r[1], 'gemini-3.8-flash-preview-0901'); // preview ranks below stable of same version
    expect(r.any((m) => m.contains('image') || m.contains('embedding') || m.contains('live') || m.contains('gemma') || m.contains('exp')), isFalse);
    expect(r.indexOf('gemini-3.8-flash') < r.indexOf('gemini-3.8-pro'), isTrue);
    expect(r.indexOf('gemini-3.8-pro') < r.indexOf('gemini-2.5-flash-lite'), isTrue);
  });

  test('latest alias wins within its tier', () {
    final r = rankModels(['gemini-3.8-flash', 'gemini-flash-latest', 'gemini-flash-lite-latest', 'gemini-pro-latest']);
    expect(r[0], 'gemini-flash-latest');
    expect(r[1], 'gemini-3.8-flash');
    expect(r.last, 'gemini-flash-lite-latest');
  });

  test('alternatives skip the failed model', () {
    final a = alternativeModels('models/gemini-2.5-flash', ['models/gemini-3.8-flash', 'models/gemini-2.5-flash', 'models/gemini-3.8-pro'], 2);
    expect(a, ['gemini-3.8-flash', 'gemini-3.8-pro']);
    expect(alternativeModels('x', [], 3), isEmpty);
  });

  test('bare and version parsing', () {
    expect(bareModel(' models/gemini-x '), 'gemini-x');
    expect(versionOf('gemini-2.5-flash'), 205);
    expect(versionOf('gemini-3-flash'), 300);
    expect(versionOf('gemini-3.12-pro'), 312);
    expect(modelScore('text-embedding-004'), isNull);
  });

  test('parses partial JSON gracefully', () {
    final i = Insights.fromJson({
      'headline': 'Hi',
      'insights': [
        {'title': 't'}
      ]
    });
    expect(i.headline, 'Hi');
    expect(i.insights.length, 1);
    expect(i.healthScore, 0.0);
  });

  test('strips markdown fences', () {
    expect(stripFences('```json\n{"a":1}\n```'), '{"a":1}');
  });

  test('extracts text and skips thoughts', () {
    const raw = '{"candidates":[{"content":{"parts":[{"text":"hidden","thought":true},{"text":"hello"}]}}]}';
    expect(extractText(raw), 'hello');
    expect(() => extractText('{"promptFeedback":{"blockReason":"SAFETY"}}'), throwsA(anything));
  });

  test('classifies retired-model errors', () {
    expect(ApiError(404, 'This model models/x is no longer available').isModelProblem, isTrue);
    expect(ApiError(400, 'Model not supported for generateContent').isModelProblem, isTrue);
    expect(ApiError(400, 'API key not valid').isModelProblem, isFalse);
    expect(ApiError(429, 'quota').isModelProblem, isFalse);
  });

  test('extracts API error messages', () {
    expect(apiMessage('{"error":{"message":"nope"}}'), 'nope');
    expect(apiMessage('plain'), 'plain');
  });

  test('schema has the required root fields', () {
    final s = insightsSchema();
    expect(s['type'], 'OBJECT');
    expect((s['required'] as List).length >= 10, isTrue);
  });
}
