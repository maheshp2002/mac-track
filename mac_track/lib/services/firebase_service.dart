import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mac_track/config/constants.dart';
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
}
