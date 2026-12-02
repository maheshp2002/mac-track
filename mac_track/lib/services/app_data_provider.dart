import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/expense_item.dart';
import 'package:mac_track/models/reminder_item.dart';
import 'package:mac_track/models/salary_schedule.dart';
import 'package:mac_track/services/firebase_service.dart';
import 'package:mac_track/services/flutter_local_notification_plugin.dart';
import 'package:mac_track/services/home_widget_service.dart';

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

class AppDataProvider extends ChangeNotifier with WidgetsBindingObserver {
  final FirebaseService _firebaseService = FirebaseService();

  StreamSubscription<User?>? _authSub;
  StreamSubscription<Map<String, dynamic>>? _masterBanksSub;
  StreamSubscription<Map<String, dynamic>>? _expenseTypesSub;
  StreamSubscription<Map<String, dynamic>>? _userBanksSub;
  StreamSubscription<Map<String, dynamic>>? _expensesSub;
  StreamSubscription<Map<String, dynamic>>? _salariesSub;
  StreamSubscription<Map<String, dynamic>>? _remindersSub;
  Timer? _salarySchedulerTimer;

  String _userEmail = '';
  bool _isLoadingExpenses = false;
  bool _isLoadingBanks = false;
  bool _expensesLoadedOnce = false;
  bool _salariesLoadedOnce = false;
  bool _isProcessingAutoSalary = false;
  String? _errorMessage;

  Map<String, dynamic> _masterBanks = {};
  Map<String, dynamic> _rawExpenseTypes = {};
  Map<String, dynamic> _rawUserBanks = {};
  Map<String, dynamic> _rawExpenses = {};
  Map<String, dynamic> _rawSalaries = {};
  Map<String, dynamic> _rawReminders = {};

  List<UserBankItem> _userBanks = [];
  List<ExpenseItem> _expenses = [];
  List<SalarySchedule> _salaries = [];
  List<ReminderItem> _reminders = [];
  Map<String, String> _categoryNameToId = {};
  Map<String, String> _categoryIdToName = {};
  String? _selectedBankId;

  AppDataProvider() {
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  String get userEmail => _userEmail;
  bool get isLoadingExpenses => _isLoadingExpenses;
  bool get isLoadingBanks => _isLoadingBanks;
  String? get errorMessage => _errorMessage;

  List<UserBankItem> get userBanks => _userBanks;
  List<ExpenseItem> get expenses => _expenses;
  List<SalarySchedule> get salaries => _salaries;
  List<ReminderItem> get reminders => _reminders;
  int get activeRemindersCount =>
      _reminders.where((r) => r.isActive && !r.isExpiredAt(DateTime.now())).length;
  String? get selectedBankId => _selectedBankId;

  SalarySchedule? get activeSalary {
    for (final s in _salaries) {
      if (s.isActive) return s;
    }
    return null;
  }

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

  String get resolvedSalaryCategoryId =>
      _categoryNameToId[AppConstants.salaryCategory] ??
      _categoryNameToId[AppConstants.salaryCategory.toLowerCase()] ??
      AppConstants.salaryCategory.toLowerCase();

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
    _syncHomeWidgets();
    notifyListeners();
  }

  void _syncHomeWidgets() {
    HomeWidgetService.syncWidgets(
      expenses: _expenses,
      userBanks: _userBanks,
      selectedBankId: _selectedBankId,
      activeSalary: activeSalary,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      checkAndProcessDueSalary();
      _deactivateExpiredReminders();
    }
  }

  void _init() {
    _seedFallbackCategories();

    _masterBanksSub = _firebaseService.streamBankData().listen(
      (data) {
        _masterBanks = data;
        _rebuildUserBanks();
      },
      onError: (_) {},
    );

    _expenseTypesSub = _firebaseService.streamExpenseTypes().listen(
      (data) {
        _rawExpenseTypes = data;
        _rebuildCategories();
        _rebuildExpenses();
      },
      onError: (_) {},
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
    _salariesSub?.cancel();
    _remindersSub?.cancel();
    _salarySchedulerTimer?.cancel();

    _userEmail = email;
    _rawUserBanks = {};
    _rawExpenses = {};
    _rawSalaries = {};
    _rawReminders = {};
    _userBanks = [];
    _expenses = [];
    _salaries = [];
    _reminders = [];
    _selectedBankId = null;
    _errorMessage = null;
    _expensesLoadedOnce = false;
    _salariesLoadedOnce = false;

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
      onError: (_) {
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
        _expensesLoadedOnce = true;
        _errorMessage = null;
        _rebuildExpenses();
        checkAndProcessDueSalary();
      },
      onError: (_) {
        _isLoadingExpenses = false;
        _errorMessage = 'Failed to load transactions';
        notifyListeners();
      },
    );

    _salariesSub = _firebaseService
        .streamGetAllData(email, FirebaseConstants.salariesCollection)
        .listen(
      (data) {
        _rawSalaries = data;
        _salariesLoadedOnce = true;
        _rebuildSalaries();
        checkAndProcessDueSalary();
      },
      onError: (_) {},
    );

    _remindersSub = _firebaseService
        .streamGetAllData(email, FirebaseConstants.remindersCollection)
        .listen(
      (data) {
        _rawReminders = data;
        _rebuildReminders();
      },
      onError: (_) {},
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

    _syncHomeWidgets();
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
    _syncHomeWidgets();
    notifyListeners();
  }

  void _rebuildSalaries() {
    final list = <SalarySchedule>[];
    _rawSalaries.forEach((docId, value) {
      if (value is Map<String, dynamic>) {
        list.add(SalarySchedule.fromMap(docId, value));
      }
    });
    list.sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    _salaries = list;
    _armSalaryTimer();
    _syncHomeWidgets();
    notifyListeners();
  }

  void _armSalaryTimer() {
    _salarySchedulerTimer?.cancel();
    final active = activeSalary;
    if (active == null) return;

    final now = DateTime.now();
    final next = active.nextOccurrence(now);
    final diff = next.difference(now);

    // Schedule an in-app timer if the next salary credit occurs within 24 hours
    if (diff.inSeconds > 0 && diff.inHours <= 24) {
      _salarySchedulerTimer = Timer(
        diff + const Duration(seconds: 2),
        checkAndProcessDueSalary,
      );
    }
  }

  Future<void> checkAndProcessDueSalary() async {
    if (_userEmail.isEmpty ||
        !_expensesLoadedOnce ||
        !_salariesLoadedOnce ||
        _isProcessingAutoSalary) {
      return;
    }

    final active = activeSalary;
    if (active == null) return;

    final now = DateTime.now();
    if (!active.isDueAt(now)) {
      _armSalaryTimer();
      return;
    }

    final monthKey = SalarySchedule.monthKey(now);
    final docId = active.autoExpenseDocId(now);
    final alreadyInExpenses = _expenses.any((e) => e.id == docId);
    if (alreadyInExpenses) {
      // Ensure salary schedule records lastCreditedMonth
      if (active.lastCreditedMonth != monthKey) {
        await _firebaseService.updateDocumentFieldString(
          _userEmail,
          FirebaseConstants.salariesCollection,
          active.id,
          'lastCreditedMonth',
          monthKey,
        );
      }
      return;
    }

    _isProcessingAutoSalary = true;
    try {
      final scheduledTime = active.scheduledDateForMonth(now.year, now.month);
      await _firebaseService.creditSalaryDepositAtomic(
        userEmail: _userEmail,
        schedule: active,
        salaryCategoryId: resolvedSalaryCategoryId,
        creditTimestamp: scheduledTime,
        monthKey: monthKey,
      );
    } catch (_) {
      // Non-fatal; will retry on next stream/resume tick
    } finally {
      _isProcessingAutoSalary = false;
    }
  }

  Future<void> saveSalarySchedule(
    SalarySchedule schedule, {
    bool creditImmediatelyIfDue = false,
  }) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    final now = DateTime.now();

    // If user chose NOT to credit retroactively for this month when adding/editing
    // a past day in the current month, mark lastCreditedMonth = currentMonth so
    // it starts fresh next month; otherwise checkAndProcessDueSalary credits it!
    SalarySchedule toSave = schedule;
    if (schedule.isActive &&
        !creditImmediatelyIfDue &&
        schedule.isDueAt(now)) {
      toSave = schedule.copyWith(
        lastCreditedMonth: SalarySchedule.monthKey(now),
      );
    }

    await _firebaseService.saveSalaryScheduleAtomic(
      userEmail: _userEmail,
      schedule: toSave,
      otherSalaryIds: _salaries.map((s) => s.id).toList(),
    );

    if (toSave.isActive && creditImmediatelyIfDue) {
      await _creditSalaryNow(toSave);
    }
  }

  Future<void> _creditSalaryNow(SalarySchedule schedule) async {
    final now = DateTime.now();
    final monthKey = SalarySchedule.monthKey(now);
    final scheduledTime = schedule.scheduledDateForMonth(now.year, now.month);
    await _firebaseService.creditSalaryDepositAtomic(
      userEmail: _userEmail,
      schedule: schedule,
      salaryCategoryId: resolvedSalaryCategoryId,
      creditTimestamp: scheduledTime.isAfter(now) ? now : scheduledTime,
      monthKey: monthKey,
    );
  }

  Future<void> creditSalaryManuallyNow(SalarySchedule schedule) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await _creditSalaryNow(schedule);
  }

  Future<void> setSalaryActive(String salaryId, bool isActive) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await _firebaseService.setSalaryActiveAtomic(
      userEmail: _userEmail,
      targetSalaryId: salaryId,
      isActive: isActive,
      allSalaryIds: _salaries.map((s) => s.id).toList(),
    );
  }

  Future<void> deleteSalarySchedule(String salaryId) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await _firebaseService.deleteExpenseData(
      _userEmail,
      salaryId,
      FirebaseConstants.salariesCollection,
    );
  }

  void _rebuildReminders() {
    final list = <ReminderItem>[];
    _rawReminders.forEach((docId, value) {
      if (value is Map<String, dynamic>) {
        list.add(ReminderItem.fromMap(docId, value));
      }
    });
    list.sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    _reminders = list;
    notifyListeners();
    _deactivateExpiredReminders();
  }

  Future<void> _deactivateExpiredReminders() async {
    if (_userEmail.isEmpty) return;
    final now = DateTime.now();
    for (final r in _reminders) {
      if (r.isActive && r.isExpiredAt(now)) {
        await Reminders.cancelReminder(r.id);
        await _firebaseService.updateDocumentFieldString(
          _userEmail,
          FirebaseConstants.remindersCollection,
          r.id,
          'isActive',
          false,
        );
      } else if (r.isActive) {
        await Reminders.scheduleReminderItem(r);
      }
    }
  }

  Future<void> saveReminder(ReminderItem item) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await _firebaseService.addData(
      _userEmail,
      item.id,
      item.toMap(),
      FirebaseConstants.remindersCollection,
    );
    if (item.isActive) {
      await Reminders.scheduleReminderItem(item);
    } else {
      await Reminders.cancelReminder(item.id);
    }
  }

  Future<void> toggleReminder(ReminderItem item, bool active) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    final updated = item.copyWith(isActive: active, updatedAt: DateTime.now());
    await _firebaseService.addData(
      _userEmail,
      updated.id,
      updated.toMap(),
      FirebaseConstants.remindersCollection,
    );
    if (active) {
      await Reminders.scheduleReminderItem(updated);
    } else {
      await Reminders.cancelReminder(updated.id);
    }
  }

  Future<void> deleteReminderItem(String id) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await Reminders.cancelReminder(id);
    await _firebaseService.deleteExpenseData(
      _userEmail,
      id,
      FirebaseConstants.remindersCollection,
    );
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
    WidgetsBinding.instance.removeObserver(this);
    _salarySchedulerTimer?.cancel();
    _authSub?.cancel();
    _masterBanksSub?.cancel();
    _expenseTypesSub?.cancel();
    _userBanksSub?.cancel();
    _expensesSub?.cancel();
    _salariesSub?.cancel();
    _remindersSub?.cancel();
    super.dispose();
  }
}
