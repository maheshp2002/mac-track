import 'dart:io';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/utils/bank_statement_parser.dart';
import 'package:mac_track/utils/transaction_semantic_classifier.dart';

class StatementImportOutcome {
  final List<Map<String, dynamic>> transactions;
  final String detectedBankFormat;
  final int duplicateCount;
  final double totalDebit;
  final double totalCredit;

  const StatementImportOutcome({
    required this.transactions,
    required this.detectedBankFormat,
    required this.duplicateCount,
    required this.totalDebit,
    required this.totalCredit,
  });
}

class CsvTransactionImporter {
  final BankStatementParser _parser = BankStatementParser();

  Future<List<Map<String, dynamic>>> importCsv({
    required String filePath,
    required String selectedBankId,
    required Map<String, String> expenseCategoryMap,
    Set<String> existingFingerprints = const {},
    BankStatementFormat? bankHint,
  }) async {
    final outcome = await importStatement(
      filePath: filePath,
      selectedBankId: selectedBankId,
      expenseCategoryMap: expenseCategoryMap,
      existingFingerprints: existingFingerprints,
      bankHint: bankHint,
    );
    return outcome.transactions;
  }

  Future<StatementImportOutcome> importStatement({
    required String filePath,
    required String selectedBankId,
    required Map<String, String> expenseCategoryMap,
    Set<String> existingFingerprints = const {},
    BankStatementFormat? bankHint,
  }) async {
    await TransactionSemanticClassifier.loadDictionary();

    final file = File(filePath);
    final effectiveHint =
        bankHint ?? BankStatementFormat.fromBankId(selectedBankId);
    final parsed =
        await _parser.parseFileDetailed(file, bankHint: effectiveHint);

    final imported = <Map<String, dynamic>>[];
    final seenFingerprints = Set<String>.from(existingFingerprints);
    int duplicates = 0;
    double totalDebit = 0;
    double totalCredit = 0;

    final otherFallbackId = expenseCategoryMap[AppConstants.otherCategory] ??
        expenseCategoryMap[AppConstants.otherCategory.toLowerCase()] ??
        AppConstants.otherCategory.toLowerCase();

    for (int idx = 0; idx < parsed.transactions.length; idx++) {
      final tx = parsed.transactions[idx];
      final isCredit = tx.isCredit;
      final amount = tx.amount;
      if (amount <= 0) continue;

      final transactionType = isCredit
          ? AppConstants.transactionTypeDeposit
          : AppConstants.transactionTypeWithdraw;

      final semantic = TransactionSemanticClassifier.infer(tx.description);
      final categoryName = (isCredit &&
              semantic.inferredCategoryName == AppConstants.otherCategory &&
              tx.description.toLowerCase().contains('salary'))
          ? AppConstants.salaryCategory
          : semantic.inferredCategoryName;

      final categoryId = expenseCategoryMap[categoryName] ??
          expenseCategoryMap[categoryName.toLowerCase()] ??
          otherFallbackId;

      final title = semantic.inferredExpenseName.isNotEmpty
          ? semantic.inferredExpenseName
          : tx.description;

      final day =
          '${tx.date.year}-${tx.date.month.toString().padLeft(2, '0')}-${tx.date.day.toString().padLeft(2, '0')}';
      final cleanTitle =
          title.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
      final fingerprint =
          '$selectedBankId|$day|$transactionType|${amount.toStringAsFixed(2)}|$cleanTitle';

      if (seenFingerprints.contains(fingerprint)) {
        duplicates++;
        continue;
      }
      seenFingerprints.add(fingerprint);

      if (isCredit) {
        totalCredit += amount;
      } else {
        totalDebit += amount;
      }

      // Unique deterministic ID per row index so same-day same-amount transactions do not collide
      final documentId =
          'stmt_${tx.date.millisecondsSinceEpoch}_${idx}_${amount.toStringAsFixed(0)}';

      imported.add({
        FirebaseConstants.documentIdField: documentId,
        FirebaseConstants.amountField: amount,
        FirebaseConstants.bankIdField: selectedBankId,
        FirebaseConstants.expenseField: title,
        FirebaseConstants.expenseCategoryField: categoryId,
        FirebaseConstants.transactionTypeField: transactionType,
        FirebaseConstants.timestampField: tx.date,
        FirebaseConstants.updatedAtField: DateTime.now(),
        FirebaseConstants.sourceField: 'statement_import',
        if (tx.reference.isNotEmpty)
          FirebaseConstants.referenceField: tx.reference,
        FirebaseConstants.isReminderCompletedField: false,
        FirebaseConstants.reminderRepetitionField: AppConstants.reminderOnce,
        FirebaseConstants.reminderTimeField: null,
      });
    }

    return StatementImportOutcome(
      transactions: imported,
      detectedBankFormat: parsed.detectedFormatLabel,
      duplicateCount: duplicates,
      totalDebit: totalDebit,
      totalCredit: totalCredit,
    );
  }
}
