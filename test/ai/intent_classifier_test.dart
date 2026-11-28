import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/services/ai/chat/intent_classifier.dart';

void main() {
  group('IntentClassifier Tests', () {
    test('classifies delete intent correctly', () {
      final res = IntentClassifier.classifyWithHeuristics('Please delete my entry from yesterday');
      expect(res.intent, equals(ChatIntent.delete));
    });

    test('classifies edit / update intent correctly', () {
      final res = IntentClassifier.classifyWithHeuristics('Change the title of my entry to A Sunny Afternoon');
      expect(res.intent, equals(ChatIntent.update));
    });

    test('classifies statistics intent correctly', () {
      final res = IntentClassifier.classifyWithHeuristics('How many entries have I written this month?');
      expect(res.intent, equals(ChatIntent.statistics));
    });

    test('classifies summarize intent correctly', () {
      final res = IntentClassifier.classifyWithHeuristics('Can you summarize my diary for August?');
      expect(res.intent, equals(ChatIntent.summarize));
    });

    test('classifies pattern analysis intent correctly', () {
      final res = IntentClassifier.classifyWithHeuristics('What recurring patterns or habits do you notice?');
      expect(res.intent, equals(ChatIntent.analyze));
    });

    test('classifies export intent correctly', () {
      final res = IntentClassifier.classifyWithHeuristics('Export my diary entries to PDF');
      expect(res.intent, equals(ChatIntent.export_));
    });

    test('classifies search question correctly', () {
      final res = IntentClassifier.classifyWithHeuristics('What did I write about my trip to Rome?');
      expect(res.intent, equals(ChatIntent.search));
    });

    test('defaults to general for casual chit-chat', () {
      final res = IntentClassifier.classifyWithHeuristics('Hello there, how are you?');
      expect(res.intent, equals(ChatIntent.general));
    });
  });
}
