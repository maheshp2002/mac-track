import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/expense_item.dart';
import 'package:mac_track/services/firebase_service.dart';

/// Built-in Indian bank catalog used alongside/fallback for Firestore masters/banks.
const Map<String, Map<String, dynamic>> kDefaultMasterBanks = {
  'hdfc': {'name': 'HDFC Bank', 'image': ''},
  'icici': {'name': 'ICICI Bank', 'image': ''},
  'sbi': {'name': 'SBI', 'image': ''},
  'kotak': {'name': 'Kotak Mahindra', 'image': ''},
  'federal': {'name': 'Federal Bank', 'image': ''},
  'canara': {'name': 'Canara Bank', 'image': ''},
  'axis': {'name': 'Axis Bank', 'image': ''},
  'pnb': {'name': 'PNB', 'image': ''},
  'bob': {'name': 'Bank of Baroda', 'image': ''},
  'idfc': {'name': 'IDFC First', 'image': ''},
  'indusind': {'name': 'IndusInd Bank', 'image': ''},
  'yes': {'name': 'Yes Bank', 'image': ''},
};

/// Built-in category fallback matching assets/json/transaction_dictionary.json.
const List<String> kDefaultCategories = [
  'Food',
  'Grocery',
  'Travel',
  'Shopping',
  'Entertainment',
  'Utilities',
  'Fuel',
  'Healthcare',
  'Education',
  'Health & Fitness',
  'Rent',
  'Salary',
  'Transfer',
  'Insurance',
  'Taxes',
  'Other',
];

class AppDataProvider extends ChangeNotifier {
  final FirebaseService _firebaseService = FirebaseService();

  StreamSubscription<User?>? _authSub;
  StreamSubscription<Map<String, dynamic>>? _masterBanksSub;
  StreamSubscription<Map<String, dynamic>>? _expenseTypesSub;
  StreamSubscription<Map<String, dynamic>>? _userBanksSub;
  StreamSubscription<Map<String, dynamic>>? _expensesSub;

  String _userEmail = '';
  bool _isLoadingExpenses = false;
  bool _isLoadingBanks = false;
  String? _errorMessage;

  Map<String, dynamic> _masterBanks = {};
  Map<String, dynamic> _rawExpenseTypes = {};
  Map<String, dynamic> _rawUserBanks = {};
  Map<String, dynamic> _rawExpenses = {};

  List<UserBankItem> _userBanks = [];
  List<ExpenseItem> _expenses = [];
  Map<String, String> _categoryNameToId = {};
  Map<String, String> _categoryIdToName = {};
  String? _selectedBankId;

  AppDataProvider() {
    _init();
  }

  String get userEmail => _userEmail;
  bool get isLoadingExpenses => _isLoadingExpenses;
  bool get isLoadingBanks => _isLoadingBanks;
  String? get errorMessage => _errorMessage;

  List<UserBankItem> get userBanks => _userBanks;
  List<ExpenseItem> get expenses => _expenses;
  String? get selectedBankId => _selectedBankId;

  Map<String, Map<String, dynamic>> get availableMasterBanks {
    final merged = <String, Map<String, dynamic>>{};
    kDefaultMasterBanks.forEach((k, v) => merged[k] = Map<String, dynamic>.from(v));
    _masterBanks.forEach((k, v) {
      if (k == AppConstants.otherCategory) return;
      if (v is Map<String, dynamic>) {
        merged[k] = v;
      }
    });
    return merged;
  }

  Map<String, String> get categoryNameToId => _categoryNameToId;
  Map<String, String> get categoryIdToName => _categoryIdToName;
  List<String> get categoryNames => _categoryNameToId.keys.toList();

  Set<String> get existingImportFingerprints =>
      _expenses.map((e) => e.importFingerprint).toSet();

  UserBankItem? get selectedBank {
    if (_selectedBankId == null) return null;
    for (final b in _userBanks) {
      if (b.bankId == _selectedBankId) return b;
    }
    return null;
  }

  UserBankItem? get primaryBank {
    for (final b in _userBanks) {
      if (b.isPrimary) return b;
    }
    return _userBanks.isNotEmpty ? _userBanks.first : null;
  }

  String bankDisplayName(String bankId) {
    for (final b in _userBanks) {
      if (b.bankId == bankId) return b.name;
    }
    final master = availableMasterBanks[bankId];
    if (master != null && master[FirebaseConstants.nameField] != null) {
      return master[FirebaseConstants.nameField].toString();
    }
    return bankId;
  }

  void selectBank(String? bankId) {
    if (_selectedBankId == bankId) return;
    _selectedBankId = bankId;
    notifyListeners();
  }

  void _init() {
    _seedFallbackCategories();

    _masterBanksSub = _firebaseService.streamBankData().listen(
      (data) {
        _masterBanks = data;
        _rebuildUserBanks();
      },
      onError: (_) {
        // Fallback banks remain active
      },
    );

    _expenseTypesSub = _firebaseService.streamExpenseTypes().listen(
      (data) {
        _rawExpenseTypes = data;
        _rebuildCategories();
        _rebuildExpenses();
      },
      onError: (_) {
        // Fallback categories remain active
      },
    );

    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      final email = user?.email ?? '';
      if (email != _userEmail) {
        _bindUserStreams(email);
      }
    });

    final currentEmail = FirebaseAuth.instance.currentUser?.email ?? '';
    if (currentEmail.isNotEmpty) {
      _bindUserStreams(currentEmail);
    }
  }

  void _seedFallbackCategories() {
    _categoryNameToId = {for (final c in kDefaultCategories) c: c.toLowerCase()};
    _categoryIdToName = {for (final c in kDefaultCategories) c.toLowerCase(): c};
  }

  void _rebuildCategories() {
    final nameToId = <String, String>{};
    final idToName = <String, String>{};

    _rawExpenseTypes.forEach((docId, data) {
      if (data is Map) {
        final name = (data[FirebaseConstants.nameField] ?? '').toString().trim();
        if (name.isNotEmpty) {
          nameToId[name] = docId;
          idToName[docId] = name;
          idToName[docId.toLowerCase()] = name;
        }
      }
    });

    // Ensure every built-in dictionary category resolves cleanly
    for (final cat in kDefaultCategories) {
      if (!nameToId.containsKey(cat)) {
        final matchingEntry = nameToId.entries.where(
          (e) => e.key.toLowerCase() == cat.toLowerCase(),
        );
        if (matchingEntry.isEmpty) {
          final fallbackId = cat.toLowerCase();
          nameToId[cat] = fallbackId;
          idToName[fallbackId] = cat;
        }
      }
    }

    _categoryNameToId = nameToId;
    _categoryIdToName = idToName;
  }

  void _bindUserStreams(String email) {
    _userBanksSub?.cancel();
    _expensesSub?.cancel();
    _userEmail = email;
    _rawUserBanks = {};
    _rawExpenses = {};
    _userBanks = [];
    _expenses = [];
    _selectedBankId = null;
    _errorMessage = null;

    if (email.isEmpty) {
      _isLoadingBanks = false;
      _isLoadingExpenses = false;
      notifyListeners();
      return;
    }

    _isLoadingBanks = true;
    _isLoadingExpenses = true;
    notifyListeners();

    _userBanksSub = _firebaseService
        .streamGetAllData(email, FirebaseConstants.userBankCollection)
        .listen(
      (data) {
        _rawUserBanks = data;
        _isLoadingBanks = false;
        _rebuildUserBanks();
      },
      onError: (e) {
        _isLoadingBanks = false;
        _errorMessage = 'Failed to load bank accounts';
        notifyListeners();
      },
    );

    _expensesSub = _firebaseService
        .streamGetAllData(email, FirebaseConstants.expenseCollection)
        .listen(
      (data) {
        _rawExpenses = data;
        _isLoadingExpenses = false;
        _errorMessage = null;
        _rebuildExpenses();
      },
      onError: (e) {
        _isLoadingExpenses = false;
        _errorMessage = 'Failed to load transactions';
        notifyListeners();
      },
    );
  }

  void _rebuildUserBanks() {
    final resolved = <UserBankItem>[];
    String? primaryId;

    for (final entry in _rawUserBanks.entries) {
      final docId = entry.key;
      final data = entry.value;
      if (data is! Map) continue;

      final rawBankId = (data[FirebaseConstants.bankIdField] ?? '').toString();
      final customName = (data[FirebaseConstants.bankNameField] ?? '').toString();
      final isOther = rawBankId == AppConstants.otherCategory;
      final bankId = isOther && customName.isNotEmpty ? customName : rawBankId;
      final isPrimary = data[FirebaseConstants.isPrimaryField] == true;

      final master = _masterBanks[rawBankId] ?? kDefaultMasterBanks[rawBankId];
      final displayName = isOther
          ? (customName.isNotEmpty ? customName : 'Custom Bank')
          : (master?[FirebaseConstants.nameField]?.toString() ??
              (customName.isNotEmpty ? customName : bankId.toUpperCase()));

      final image = master?[FirebaseConstants.imageField]?.toString() ?? '';

      resolved.add(UserBankItem(
        documentId: docId,
        bankId: bankId,
        name: displayName,
        image: image,
        isPrimary: isPrimary,
      ));

      if (isPrimary) primaryId = bankId;
    }

    // Sort primary bank first, then alphabetically
    resolved.sort((a, b) {
      if (a.isPrimary != b.isPrimary) return a.isPrimary ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    _userBanks = resolved;

    final validIds = resolved.map((b) => b.bankId).toSet();
    if (_selectedBankId == null || !validIds.contains(_selectedBankId)) {
      _selectedBankId =
          primaryId ?? (resolved.isNotEmpty ? resolved.first.bankId : null);
    }

    notifyListeners();
  }

  void _rebuildExpenses() {
    final items = <ExpenseItem>[];

    _rawExpenses.forEach((docId, value) {
      if (value is! Map<String, dynamic>) return;
      final rawCat =
          (value[FirebaseConstants.expenseCategoryField] ?? '').toString();
      final resolvedCat = _categoryIdToName[rawCat] ??
          _categoryIdToName[rawCat.toLowerCase()] ??
          (rawCat.isNotEmpty ? rawCat : AppConstants.otherCategory);

      items.add(ExpenseItem.fromMap(
        docId,
        value,
        resolvedCategoryName: resolvedCat,
      ));
    });

    items.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    _expenses = items;
    notifyListeners();
  }

  Future<void> addOrUpdateExpense({
    String? documentId,
    required Map<String, dynamic> data,
  }) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    if (documentId != null) {
      await _firebaseService.updatedExpenseData(
        _userEmail,
        documentId,
        data,
        FirebaseConstants.expenseCollection,
      );
    } else {
      final newId =
          '${DateTime.now().microsecondsSinceEpoch}_${data[FirebaseConstants.amountField]}';
      await _firebaseService.addData(
        _userEmail,
        newId,
        data,
        FirebaseConstants.expenseCollection,
      );
    }
  }

  Future<void> deleteExpense(String expenseId) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await _firebaseService.deleteExpenseData(
      _userEmail,
      expenseId,
      FirebaseConstants.expenseCollection,
    );
  }

  Future<void> deleteExpensesBatch(Iterable<String> expenseIds) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await _firebaseService.batchDeleteExpenses(_userEmail, expenseIds);
  }

  Future<void> importExpensesBatch(List<Map<String, dynamic>> items) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await _firebaseService.batchAddExpenses(_userEmail, items);
  }

  Future<void> setPrimaryBank(String docId) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await _firebaseService.setPrimaryBankAtomic(
      userEmail: _userEmail,
      targetDocId: docId,
      allBankDocIds: _userBanks.map((b) => b.documentId).toList(),
    );
  }

  Future<void> deleteBank(UserBankItem bank) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await _firebaseService.deleteBankAndExpenses(
      userEmail: _userEmail,
      bankDocId: bank.documentId,
      bankId: bank.bankId,
      bankName: bank.name,
    );
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _masterBanksSub?.cancel();
    _expenseTypesSub?.cancel();
    _userBanksSub?.cancel();
    _expensesSub?.cancel();
    super.dispose();
  }
}

