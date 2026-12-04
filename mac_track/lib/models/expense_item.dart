import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mac_track/config/constants.dart';

DateTime parseFirestoreDate(dynamic raw, {DateTime? fallback}) {
  if (raw is Timestamp) return raw.toDate();
  if (raw is DateTime) return raw;
  if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
  if (raw is String) {
    final parsed = DateTime.tryParse(raw);
    if (parsed != null) return parsed;
  }
  return fallback ?? DateTime.now();
}

class ExpenseItem {
  final String id;
  final double amount;
  final String bankId;
  final String title;
  final String categoryId;
  final String categoryName;
  final String transactionType;
  final DateTime timestamp;
  final DateTime? updatedAt;
  final String? counterpartyName;
  final String? counterpartyPhone;
  final String? reference;
  final String? source;
  final String? creditCardId;
  final String? creditCardName;
  final String? emiPlanId;
  final String? note;
  final Map<String, dynamic> raw;

  const ExpenseItem({
    required this.id,
    required this.amount,
    required this.bankId,
    required this.title,
    required this.categoryId,
    required this.categoryName,
    required this.transactionType,
    required this.timestamp,
    this.updatedAt,
    this.counterpartyName,
    this.counterpartyPhone,
    this.reference,
    this.source,
    this.creditCardId,
    this.creditCardName,
    this.emiPlanId,
    this.note,
    required this.raw,
  });

  bool get isDeposit =>
      transactionType == AppConstants.transactionTypeDeposit;
  bool get isWithdraw =>
      transactionType == AppConstants.transactionTypeWithdraw;
  bool get isTransfer =>
      transactionType == AppConstants.transactionTypeTransfer;
  bool get isCreditExpense =>
      transactionType == AppConstants.transactionTypeCreditExpense;
  bool get isCardBillSettlement =>
      source == 'credit_card_bill_pay' || source == 'credit_card_repayment';

  /// Signed cash impact on the linked bank account.
  /// Credit Card expenses do NOT deduct from the bank until settled on due date.
  double get bankBalanceDelta {
    if (isCreditExpense) return 0.0;
    return isDeposit ? amount : -amount;
  }

  bool get isSalary =>
      isDeposit &&
      (categoryName.toLowerCase() == AppConstants.salaryCategory.toLowerCase() ||
          categoryId.toLowerCase() ==
              AppConstants.salaryCategory.toLowerCase() ||
          title.toLowerCase().contains('salary'));

  /// Deduplication fingerprint used during statement imports
  String get importFingerprint {
    final day =
        '${timestamp.year}-${timestamp.month.toString().padLeft(2, '0')}-${timestamp.day.toString().padLeft(2, '0')}';
    final cleanTitle =
        title.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
    return '$bankId|$day|$transactionType|${amount.toStringAsFixed(2)}|$cleanTitle';
  }

  factory ExpenseItem.fromMap(
    String id,
    Map<String, dynamic> data, {
    String? resolvedCategoryName,
  }) {
    final rawAmount = data[FirebaseConstants.amountField];
    final double parsedAmount = rawAmount is num
        ? rawAmount.toDouble()
        : double.tryParse(rawAmount?.toString() ?? '0') ?? 0.0;

    final rawCat =
        (data[FirebaseConstants.expenseCategoryField] ?? '').toString();
    final catName = (resolvedCategoryName != null &&
            resolvedCategoryName.isNotEmpty)
        ? resolvedCategoryName
        : (rawCat.isNotEmpty ? rawCat : AppConstants.otherCategory);

    final rawType =
        (data[FirebaseConstants.transactionTypeField] ?? '').toString();
    final normalizedType = rawType.isNotEmpty
        ? rawType
        : AppConstants.transactionTypeWithdraw;

    return ExpenseItem(
      id: id,
      amount: parsedAmount,
      bankId: (data[FirebaseConstants.bankIdField] ?? '').toString(),
      title: (data[FirebaseConstants.expenseField] ?? '').toString(),
      categoryId: rawCat,
      categoryName: catName,
      transactionType: normalizedType,
      timestamp: parseFirestoreDate(data[FirebaseConstants.timestampField]),
      updatedAt: data[FirebaseConstants.updatedAtField] != null
          ? parseFirestoreDate(data[FirebaseConstants.updatedAtField])
          : null,
      counterpartyName: data[FirebaseConstants.counterpartyNameField]?.toString(),
      counterpartyPhone:
          data[FirebaseConstants.counterpartyPhoneField]?.toString(),
      reference: data[FirebaseConstants.referenceField]?.toString(),
      source: data[FirebaseConstants.sourceField]?.toString(),
      creditCardId: data[FirebaseConstants.creditCardIdField]?.toString(),
      creditCardName: data[FirebaseConstants.creditCardNameField]?.toString(),
      emiPlanId: data[FirebaseConstants.emiPlanIdField]?.toString(),
      note: data[FirebaseConstants.noteField]?.toString(),
      raw: data,
    );
  }
}

class UserBankItem {
  final String documentId;
  final String bankId;
  final String name;
  final String image;
  final bool isPrimary;

  const UserBankItem({
    required this.documentId,
    required this.bankId,
    required this.name,
    required this.image,
    required this.isPrimary,
  });

  Map<String, dynamic> toLegacyMap() => {
        FirebaseConstants.primaryIdField: bankId,
        FirebaseConstants.nameField: name,
        FirebaseConstants.imageField: image,
        FirebaseConstants.isPrimaryField: isPrimary,
        FirebaseConstants.documentIdField: documentId,
      };
}

