import 'dart:convert';
import 'package:flutter/services.dart';
import '../config/constants.dart';

class CsvSemanticResult {
  final String inferredCategoryName;
  final String inferredExpenseName;
  final double confidence;

  CsvSemanticResult({
    required this.inferredCategoryName,
    required this.inferredExpenseName,
    required this.confidence,
  });
}

class TransactionSemanticClassifier {
  static final Map<String, List<String>> _dictionary = {};

  /// Load JSON dictionary from assets (only once).
  static Future<void> loadDictionary() async {
    if (_dictionary.isNotEmpty) return;
    final jsonStr =
        await rootBundle.loadString('assets/json/transaction_dictionary.json');
    final data = json.decode(jsonStr) as Map<String, dynamic>;

    _dictionary.clear();
    data.forEach((category, list) {
      _dictionary[category] =
          (list as List).map((e) => e.toString()).toList();
    });
  }

  /// Allows unit tests or non-Flutter contexts to seed dictionary directly.
  static void seedDictionaryForTesting(Map<String, List<String>> entries) {
    _dictionary
      ..clear()
      ..addAll(entries);
  }

  static CsvSemanticResult infer(String rawDesc) {
    final desc = _normalize(rawDesc);

    String bestCategory = AppConstants.otherCategory;
    String bestKeyword = '';
    double bestScore = 0;

    _dictionary.forEach((category, keywords) {
      for (final keyword in keywords) {
        final normKey = _normalize(keyword);
        if (normKey.isEmpty) continue;
        if (desc.contains(normKey)) {
          final specificity = _specificityBonus(normKey);
          final confidence = normKey.length * specificity;

          if (confidence > bestScore) {
            bestScore = confidence;
            bestCategory = category;
            bestKeyword = _toTitleCase(normKey);
          }
        }
      }
    });

    if (bestScore > 0) {
      return CsvSemanticResult(
        inferredCategoryName: bestCategory,
        inferredExpenseName: bestKeyword,
        confidence: bestScore,
      );
    }

    return CsvSemanticResult(
      inferredCategoryName: AppConstants.otherCategory,
      inferredExpenseName: _fallbackLabel(rawDesc),
      confidence: 0.1,
    );
  }

  static String _normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static double _specificityBonus(String keyword) {
    if (keyword.length > 10) return 1.25;
    if (keyword.length > 6) return 1.1;
    return 1.0;
  }

  static String _toTitleCase(String text) {
    return text
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  static String _fallbackLabel(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'^(upi|neft|imps|rtgs|pos|atm|ach)[/\-\s]*', caseSensitive: false), '')
        .replaceAll(RegExp(r'[/\-_]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final parts = cleaned
        .split(' ')
        .where((p) => p.isNotEmpty && !RegExp(r'^\d{5,}$').hasMatch(p))
        .take(3)
        .toList();
    if (parts.isEmpty) {
      final rawParts = raw.trim().split(RegExp(r'\s+'));
      return rawParts.take(2).join(' ');
    }
    return parts.join(' ');
  }
}
