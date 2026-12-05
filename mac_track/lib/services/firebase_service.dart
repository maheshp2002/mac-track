import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/credit_card_item.dart';
import 'package:mac_track/models/emi_plan.dart';
import 'package:mac_track/models/salary_schedule.dart';

class FirebaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<Map<String, dynamic>> streamBankData() {
    return _firestore
        .collection(FirebaseConstants.mastersCollection)
        .doc(FirebaseConstants.banksCollection)
        .collection(FirebaseConstants.banksCollection)
        .snapshots()
        .map((snapshot) {
      return {for (var doc in snapshot.docs) doc.id: doc.data()};
    });
  }

  Future<void> addData(
    String userEmail,
    String documentId,
    Map<String, dynamic> data,
    String collectionName,
  ) async {
    await _firestore
        .collection(FirebaseConstants.usersCollection)
        .doc(userEmail)
        .collection(collectionName)
        .doc(documentId)
        .set(data);
  }

  /// Chunked Firestore batch write (max 450 operations per batch)
  Future<void> batchAddExpenses(
    String userEmail,
    List<Map<String, dynamic>> items,
  ) async {
    const int chunkSize = 450;
    final colRef = _firestore
        .collection(FirebaseConstants.usersCollection)
        .doc(userEmail)
        .collection(FirebaseConstants.expenseCollection);

    for (int i = 0; i < items.length; i += chunkSize) {
      final chunk = items.sublist(
        i,
        i + chunkSize > items.length ? items.length : i + chunkSize,
      );
      final batch = _firestore.batch();
      for (final item in chunk) {
        final docId = item[FirebaseConstants.documentIdField]?.toString() ??
            colRef.doc().id;
        batch.set(colRef.doc(docId), item);
      }
      await batch.commit();
    }
  }

  /// Chunked Firestore batch delete
  Future<void> batchDeleteExpenses(
    String userEmail,
    Iterable<String> expenseIds,
  ) async {
    final ids = expenseIds.toList();
    if (ids.isEmpty) return;

    const int chunkSize = 450;
    final colRef = _firestore
        .collection(FirebaseConstants.usersCollection)
        .doc(userEmail)
        .collection(FirebaseConstants.expenseCollection);

    for (int i = 0; i < ids.length; i += chunkSize) {
      final chunk = ids.sublist(
        i,
        i + chunkSize > ids.length ? ids.length : i + chunkSize,
      );
      final batch = _firestore.batch();
      for (final id in chunk) {
        batch.delete(colRef.doc(id));
      }
      await batch.commit();
    }
  }

  Stream<Map<String, dynamic>> streamGetAllData(
      String userEmail, String collectionName) {
    if (userEmail.isEmpty) return Stream.value({});
    return _firestore
        .collection(FirebaseConstants.usersCollection)
        .doc(userEmail)
        .collection(collectionName)
        .snapshots()
        .map((snapshot) {
      return {for (var doc in snapshot.docs) doc.id: doc.data()};
    });
  }

  Stream<Map<String, dynamic>> streamUserBankData(
      String userEmail, String collectionName) {
    return streamGetAllData(userEmail, collectionName);
  }

  Stream<Map<String, dynamic>> streamExpenseTypes() {
    return _firestore
        .collection(FirebaseConstants.mastersCollection)
        .doc(FirebaseConstants.expenseTypesCollection)
        .collection(FirebaseConstants.expenseTypesCollection)
        .snapshots()
        .map((snapshot) {
      return {
        for (var doc in snapshot.docs) doc.id: doc.data(),
      };
    });
  }

  Stream<Map<String, dynamic>> streamGetDataInUserById(
    String userEmail,
    String collectionName,
    String documentId,
  ) {
    if (userEmail.isEmpty || documentId.isEmpty) return Stream.value({});
    return _firestore
        .collection(FirebaseConstants.usersCollection)
        .doc(userEmail)
        .collection(collectionName)
        .doc(documentId)
        .snapshots()
        .map((snapshot) => snapshot.data() ?? {});
  }

  Future<void> updatedExpenseData(
    String userEmail,
    String documentId,
    Map<String, dynamic> data,
    String collectionName,
  ) async {
    await _firestore
        .collection(FirebaseConstants.usersCollection)
        .doc(userEmail)
        .collection(collectionName)
        .doc(documentId)
        .update(data);
  }

  Future<void> deleteExpenseData(
    String userEmail,
    String documentId,
    String collectionName,
  ) async {
    await _firestore
        .collection(FirebaseConstants.usersCollection)
        .doc(userEmail)
        .collection(collectionName)
        .doc(documentId)
        .delete();
  }

  Future<void> updateDocumentFieldString(
    String? userEmail,
    String collectionName,
    String documentId,
    String fieldName,
    dynamic fieldValue,
  ) async {
    if (userEmail == null || userEmail.isEmpty) return;
    await _firestore
        .collection(FirebaseConstants.usersCollection)
        .doc(userEmail)
        .collection(collectionName)
        .doc(documentId)
        .update({fieldName: fieldValue});
  }

  Future<void> setPrimaryBankAtomic({
    required String userEmail,
    required String targetDocId,
    required List<String> allBankDocIds,
  }) async {
    final colRef = _firestore
        .collection(FirebaseConstants.usersCollection)
        .doc(userEmail)
        .collection(FirebaseConstants.userBankCollection);

    final batch = _firestore.batch();
    for (final docId in allBankDocIds) {
      batch.update(colRef.doc(docId), {
        FirebaseConstants.isPrimaryField: docId == targetDocId,
      });
    }
    await batch.commit();
  }

  Future<void> deleteBankAndExpenses({
    required String userEmail,
    required String bankDocId,
    required String bankId,
    String? bankName,
  }) async {
    final userDoc =
        _firestore.collection(FirebaseConstants.usersCollection).doc(userEmail);

    final expenseSnap = await userDoc
        .collection(FirebaseConstants.expenseCollection)
        .get();

    final matchingIds = <String>[];
    for (final doc in expenseSnap.docs) {
      final docBankId = doc.data()[FirebaseConstants.bankIdField]?.toString();
      if (docBankId == bankId ||
          (bankName != null && bankName.isNotEmpty && docBankId == bankName)) {
        matchingIds.add(doc.id);
      }
    }

    await batchDeleteExpenses(userEmail, matchingIds);
    await userDoc
        .collection(FirebaseConstants.userBankCollection)
        .doc(bankDocId)
        .delete();
  }

  /// Atomically saves a salary schedule and enforces that at most ONE salary is active.
  Future<void> saveSalaryScheduleAtomic({
    required String userEmail,
    required SalarySchedule schedule,
    required List<String> otherSalaryIds,
  }) async {
    final colRef = _firestore
        .collection(FirebaseConstants.usersCollection)
        .doc(userEmail)
        .collection(FirebaseConstants.salariesCollection);

    final batch = _firestore.batch();
    if (schedule.isActive) {
      for (final otherId in otherSalaryIds) {
        if (otherId == schedule.id) continue;
        batch.update(colRef.doc(otherId), {'isActive': false});
      }
    }
    batch.set(colRef.doc(schedule.id), schedule.toMap());
    await batch.commit();
  }

  Future<void> setSalaryActiveAtomic({
    required String userEmail,
    required String targetSalaryId,
    required bool isActive,
    required List<String> allSalaryIds,
  }) async {
    final colRef = _firestore
        .collection(FirebaseConstants.usersCollection)
        .doc(userEmail)
        .collection(FirebaseConstants.salariesCollection);

    final batch = _firestore.batch();
    for (final id in allSalaryIds) {
      batch.update(colRef.doc(id), {
        'isActive': isActive ? (id == targetSalaryId) : false,
        'updatedAt': DateTime.now(),
      });
    }
    await batch.commit();
  }

  Future<void> creditSalaryDepositAtomic({
    required String userEmail,
    required SalarySchedule schedule,
    required String salaryCategoryId,
    required DateTime creditTimestamp,
    required String monthKey,
  }) async {
    final userDoc =
        _firestore.collection(FirebaseConstants.usersCollection).doc(userEmail);
    final expenseDocId = schedule.autoExpenseDocId(creditTimestamp);

    final batch = _firestore.batch();
    batch.set(
      userDoc.collection(FirebaseConstants.expenseCollection).doc(expenseDocId),
      {
        FirebaseConstants.documentIdField: expenseDocId,
        FirebaseConstants.amountField: schedule.amount,
        FirebaseConstants.bankIdField: schedule.bankId,
        FirebaseConstants.expenseField: schedule.title,
        FirebaseConstants.expenseCategoryField: salaryCategoryId,
        FirebaseConstants.transactionTypeField:
            AppConstants.transactionTypeDeposit,
        FirebaseConstants.timestampField: creditTimestamp,
        FirebaseConstants.updatedAtField: DateTime.now(),
        FirebaseConstants.sourceField: 'auto_salary',
      },
    );
    batch.update(
      userDoc.collection(FirebaseConstants.salariesCollection).doc(schedule.id),
      {
        'lastCreditedMonth': monthKey,
        'updatedAt': DateTime.now(),
      },
    );
    await batch.commit();
  }

  Future<void> addNotificationExpense({
    required double amount,
    required String type,
    required DateTime timestamp,
    required String userEmail,
  }) async {
    final expenseData = {
      FirebaseConstants.amountField: amount,
      FirebaseConstants.typeField: type,
      FirebaseConstants.bankIdField: "auto-detected",
      FirebaseConstants.timestampField: timestamp,
      FirebaseConstants.sourceField: "notification",
    };

    await _firestore
        .collection(FirebaseConstants.usersCollection)
        .doc(userEmail)
        .collection(FirebaseConstants.expenseCollection)
        .add(expenseData);
  }

  Stream<Map<String, dynamic>> streamGetAllDataForReport(
      String userEmail, String collectionName) {
    return streamGetAllData(userEmail, collectionName);
  }

  Future<void> addCounterparty({
    required String userEmail,
    required String documentId,
    required Map<String, dynamic> data,
  }) async {
    await _firestore
        .collection(FirebaseConstants.usersCollection)
        .doc(userEmail)
        .collection(FirebaseConstants.counterpartyCollection)
        .doc(documentId)
        .set(data);
  }

  Future<void> deleteCounterparty({
    required String userEmail,
    required String documentId,
  }) async {
    await _firestore
        .collection(FirebaseConstants.usersCollection)
        .doc(userEmail)
        .collection(FirebaseConstants.counterpartyCollection)
        .doc(documentId)
        .delete();
  }

  /// Atomically posts bank bill-settlement expense(s) for a credit card cycle and
  /// marks [cycleMonthKey] settled so scheduled auto-pay does not run twice.
  Future<void> settleCreditCardCycleAtomic({
    required String userEmail,
    required CreditCardItem card,
    required String cycleMonthKey,
    required Map<String, double> bankAmounts,
    required String categoryId,
    required DateTime settlementTimestamp,
    required String payMode,
    required bool isEarly,
  }) async {
    final userDoc =
        _firestore.collection(FirebaseConstants.usersCollection).doc(userEmail);
    final batch = _firestore.batch();
    double totalPaid = 0;

    bankAmounts.forEach((bankId, amount) {
      if (amount <= 0 || bankId.isEmpty) return;
      totalPaid += amount;
      final suffix = isEarly
          ? 'early_${settlementTimestamp.microsecondsSinceEpoch}_$bankId'
          : 'auto_$bankId';
      final expenseDocId = 'cc_pay_${card.id}_${cycleMonthKey}_$suffix';
      final labelSuffix = payMode == CreditCardItem.payModeMin
          ? 'Min Pay'
          : (isEarly ? 'Early Pay' : 'Auto Bill');
      batch.set(
        userDoc
            .collection(FirebaseConstants.expenseCollection)
            .doc(expenseDocId),
        {
          FirebaseConstants.documentIdField: expenseDocId,
          FirebaseConstants.amountField: amount,
          FirebaseConstants.bankIdField: bankId,
          FirebaseConstants.expenseField: '${card.cardName} ($labelSuffix)',
          FirebaseConstants.expenseCategoryField: categoryId,
          FirebaseConstants.transactionTypeField:
              AppConstants.transactionTypeWithdraw,
          FirebaseConstants.timestampField: settlementTimestamp,
          FirebaseConstants.updatedAtField: DateTime.now(),
          FirebaseConstants.sourceField: 'credit_card_bill_pay',
          FirebaseConstants.creditCardIdField: card.id,
          FirebaseConstants.creditCardNameField: card.cardName,
          FirebaseConstants.billingMonthKeyField: cycleMonthKey,
        },
      );
    });

    if (totalPaid <= 0) return;

    batch.update(
      userDoc.collection(FirebaseConstants.creditCardsCollection).doc(card.id),
      {
        'settledMonths.$cycleMonthKey': {
          'amount': totalPaid,
          'mode': payMode,
          'early': isEarly,
          'paidAt': settlementTimestamp,
        },
        'updatedAt': DateTime.now(),
      },
    );

    await batch.commit();
  }

  /// Atomically posts an EMI installment (either normal bank Withdraw or Credit Card Expense)
  /// and advances [paidInstallments] on the [EmiPlan].
  Future<void> postEmiInstallmentAtomic({
    required String userEmail,
    required EmiPlan emi,
    required int installmentNumber,
    required DateTime postTimestamp,
    required String monthKey,
  }) async {
    final userDoc =
        _firestore.collection(FirebaseConstants.usersCollection).doc(userEmail);
    final docId = emi.autoExpenseDocId(installmentNumber);
    final isCardEmi = emi.isCreditCardEmi;

    final batch = _firestore.batch();
    batch.set(
      userDoc.collection(FirebaseConstants.expenseCollection).doc(docId),
      {
        FirebaseConstants.documentIdField: docId,
        FirebaseConstants.amountField: emi.monthlyAmount,
        FirebaseConstants.bankIdField: emi.bankId,
        FirebaseConstants.expenseField:
            '${emi.title} (EMI $installmentNumber/${emi.tenureMonths})',
        FirebaseConstants.expenseCategoryField: emi.categoryId,
        FirebaseConstants.transactionTypeField: isCardEmi
            ? AppConstants.transactionTypeCreditExpense
            : AppConstants.transactionTypeWithdraw,
        FirebaseConstants.timestampField: postTimestamp,
        FirebaseConstants.updatedAtField: DateTime.now(),
        FirebaseConstants.sourceField:
            isCardEmi ? 'emi_credit_card' : 'emi_auto',
        FirebaseConstants.emiPlanIdField: emi.id,
        if (isCardEmi) FirebaseConstants.creditCardIdField: emi.creditCardId,
        if (isCardEmi)
          FirebaseConstants.creditCardNameField: emi.creditCardName,
      },
    );

    batch.update(
      userDoc.collection(FirebaseConstants.emiPlansCollection).doc(emi.id),
      {
        'paidInstallments': installmentNumber,
        'lastPostedMonth': monthKey,
        'isActive': installmentNumber < emi.tenureMonths,
        'updatedAt': DateTime.now(),
      },
    );

    await batch.commit();
  }

  /// Fetches raw Firestore snapshots for every subcollection belonging to [userEmail].
  Future<Map<String, Map<String, Map<String, dynamic>>>>
      fetchAllUserCollections({
    required String userEmail,
    required List<String> collectionNames,
  }) async {
    final userDoc =
        _firestore.collection(FirebaseConstants.usersCollection).doc(userEmail);

    final snapshots = await Future.wait(
      collectionNames.map((name) => userDoc.collection(name).get()),
    );

    final result = <String, Map<String, Map<String, dynamic>>>{};
    for (int i = 0; i < collectionNames.length; i++) {
      final docsMap = <String, Map<String, dynamic>>{};
      for (final doc in snapshots[i].docs) {
        docsMap[doc.id] = doc.data();
      }
      result[collectionNames[i]] = docsMap;
    }
    return result;
  }

  /// Restores [collections] into [userEmail] preserving every exact document ID.
  /// When [replaceExisting] is true, clears existing documents in those collections first.
  Future<void> restoreAllUserCollections({
    required String userEmail,
    required Map<String, Map<String, Map<String, dynamic>>> collections,
    required List<String> collectionNames,
    required bool replaceExisting,
  }) async {
    const int chunkSize = 400;
    final userDoc =
        _firestore.collection(FirebaseConstants.usersCollection).doc(userEmail);

    if (replaceExisting) {
      final existingSnaps = await Future.wait(
        collectionNames.map((name) => userDoc.collection(name).get()),
      );
      final deleteRefs = <DocumentReference<Map<String, dynamic>>>[];
      for (final snap in existingSnaps) {
        for (final doc in snap.docs) {
          deleteRefs.add(doc.reference);
        }
      }
      for (int i = 0; i < deleteRefs.length; i += chunkSize) {
        final chunk = deleteRefs.sublist(
          i,
          i + chunkSize > deleteRefs.length ? deleteRefs.length : i + chunkSize,
        );
        final batch = _firestore.batch();
        for (final ref in chunk) {
          batch.delete(ref);
        }
        await batch.commit();
      }
    }

    final writeOps = <MapEntry<DocumentReference<Map<String, dynamic>>, Map<String, dynamic>>>[];
    for (final colName in collectionNames) {
      final docs = collections[colName];
      if (docs == null || docs.isEmpty) continue;
      final colRef = userDoc.collection(colName);
      docs.forEach((docId, data) {
        writeOps.add(MapEntry(colRef.doc(docId), data));
      });
    }

    for (int i = 0; i < writeOps.length; i += chunkSize) {
      final chunk = writeOps.sublist(
        i,
        i + chunkSize > writeOps.length ? writeOps.length : i + chunkSize,
      );
      final batch = _firestore.batch();
      for (final entry in chunk) {
        batch.set(entry.key, entry.value);
      }
      await batch.commit();
    }
  }

  Future<void> addSelfTransferAtomic({
    required String userEmail,
    required Map<String, dynamic> sourceExpenseData,
    required Map<String, dynamic> targetExpenseData,
  }) async {
    final colRef = _firestore
        .collection(FirebaseConstants.usersCollection)
        .doc(userEmail)
        .collection(FirebaseConstants.expenseCollection);

    final stamp = DateTime.now().microsecondsSinceEpoch;
    final sourceId = '${stamp}_self_out';
    final targetId = '${stamp + 1}_self_in';

    final batch = _firestore.batch();
    batch.set(colRef.doc(sourceId), {
      ...sourceExpenseData,
      FirebaseConstants.documentIdField: sourceId,
      FirebaseConstants.linkedTransferIdField: targetId,
    });
    batch.set(colRef.doc(targetId), {
      ...targetExpenseData,
      FirebaseConstants.documentIdField: targetId,
      FirebaseConstants.linkedTransferIdField: sourceId,
    });
    await batch.commit();
  }

  /// Permanently deletes all subcollection documents and the root user document.
  Future<void> deleteAllUserAccountData({
    required String userEmail,
    required List<String> collectionNames,
  }) async {
    const int chunkSize = 400;
    final userDoc =
        _firestore.collection(FirebaseConstants.usersCollection).doc(userEmail);

    final snaps = await Future.wait(
      collectionNames.map((name) => userDoc.collection(name).get()),
    );
    final deleteRefs = <DocumentReference<Map<String, dynamic>>>[];
    for (final snap in snaps) {
      for (final doc in snap.docs) {
        deleteRefs.add(doc.reference);
      }
    }
    for (int i = 0; i < deleteRefs.length; i += chunkSize) {
      final chunk = deleteRefs.sublist(
        i,
        i + chunkSize > deleteRefs.length ? deleteRefs.length : i + chunkSize,
      );
      final batch = _firestore.batch();
      for (final ref in chunk) {
        batch.delete(ref);
      }
      await batch.commit();
    }

    await userDoc.delete();
  }
}
