import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/credit_card_item.dart';
import 'package:mac_track/models/emi_plan.dart';
import 'package:mac_track/models/expense_item.dart';
import 'package:mac_track/models/reminder_item.dart';
import 'package:mac_track/models/salary_schedule.dart';
import 'package:mac_track/services/account_backup_service.dart';
import 'package:mac_track/services/firebase_service.dart';
import 'package:mac_track/services/flutter_local_notification_plugin.dart';
import 'package:mac_track/services/home_widget_service.dart';

class CreditCardLedger {
  final double totalCharges;
  final double totalRepayments;
  final double outstanding;
  final Map<String, double> unpaidByBank;
  final List<ExpenseItem> unpaidCharges;
  final List<ExpenseItem> paidCharges;
  final Map<String, double> remainingUnpaidByExpenseId;

  const CreditCardLedger({
    required this.totalCharges,
    required this.totalRepayments,
    required this.outstanding,
    required this.unpaidByBank,
    this.unpaidCharges = const [],
    this.paidCharges = const [],
    this.remainingUnpaidByExpenseId = const {},
  });

  static CreditCardLedger computeForCard({
    required CreditCardItem card,
    required List<ExpenseItem> expenses,
    DateTime? chargesBeforeOrOn,
    String? fallbackBankId,
  }) {
    final charges = <ExpenseItem>[];
    double totalCharges = 0;
    double totalRepayments = 0;

    for (final tx in expenses) {
      if (tx.creditCardId != card.id) continue;
      if (tx.isCreditExpense) {
        if (chargesBeforeOrOn != null && tx.timestamp.isAfter(chargesBeforeOrOn)) {
          continue;
        }
        charges.add(tx);
        totalCharges += tx.amount;
      } else if (tx.isCardBillSettlement || tx.isDeposit) {
        totalRepayments += tx.amount;
      }
    }

    final outstanding = math.max(0.0, totalCharges - totalRepayments);
    charges.sort((a, b) => a.timestamp.compareTo(b.timestamp));

    // Allocate prior repayments FIFO against credit expenses so unpaid dues
    // accurately stay mapped to the bank selected when creating each expense,
    // and paid vs unpaid charges separate cleanly into PAYMENTS vs RECENT.
    double remainingRepay = totalRepayments;
    final bankTotals = <String, double>{};
    final unpaidCharges = <ExpenseItem>[];
    final paidCharges = <ExpenseItem>[];
    final remainingByExpense = <String, double>{};

    for (final c in charges) {
      if (c.amount <= remainingRepay) {
        remainingRepay -= c.amount;
        paidCharges.add(c);
        continue;
      }
      final unpaidPart = c.amount - remainingRepay;
      remainingRepay = 0;
      unpaidCharges.add(c);
      remainingByExpense[c.id] = unpaidPart;
      final targetBank = c.bankId.isNotEmpty
          ? c.bankId
          : (card.defaultSettlementBankId.isNotEmpty
              ? card.defaultSettlementBankId
              : (fallbackBankId ?? ''));
      if (targetBank.isNotEmpty && unpaidPart > 0) {
        bankTotals[targetBank] = (bankTotals[targetBank] ?? 0) + unpaidPart;
      }
    }

    unpaidCharges.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    paidCharges.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    return CreditCardLedger(
      totalCharges: totalCharges,
      totalRepayments: totalRepayments,
      outstanding: outstanding,
      unpaidByBank: bankTotals,
      unpaidCharges: unpaidCharges,
      paidCharges: paidCharges,
      remainingUnpaidByExpenseId: remainingByExpense,
    );
  }
}

/// Maps a requested [payAmount] proportionally onto [unpaidByBank], or
/// falls back cleanly to [fallbackBankId] when no per-expense banks are mapped.
Map<String, double> allocatePaymentAcrossBanks({
  required double payAmount,
  required Map<String, double> unpaidByBank,
  required String fallbackBankId,
}) {
  if (payAmount <= 0) return {};
  final entries = unpaidByBank.entries.where((e) => e.value > 0).toList();
  if (entries.isEmpty) {
    return fallbackBankId.isNotEmpty ? {fallbackBankId: payAmount} : {};
  }
  final totalUnpaid = entries.fold<double>(0.0, (s, e) => s + e.value);
  if (totalUnpaid <= 0) {
    return fallbackBankId.isNotEmpty ? {fallbackBankId: payAmount} : {};
  }
  if (payAmount >= totalUnpaid) {
    return {for (final e in entries) e.key: e.value};
  }

  final allocated = <String, double>{};
  double remaining = payAmount;
  for (int i = 0; i < entries.length; i++) {
    final e = entries[i];
    if (i == entries.length - 1) {
      if (remaining > 0) allocated[e.key] = remaining;
    } else {
      final share = ((e.value / totalUnpaid) * payAmount).roundToDouble();
      final capped = math.min(remaining, share);
      if (capped > 0) {
        allocated[e.key] = capped;
        remaining -= capped;
      }
    }
  }
  return allocated;
}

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
  'Trip',
  'Shopping',
  'Entertainment',
  'Utilities',
  'Fuel',
  'Healthcare',
  'Education',
  'Health & Fitness',
  'Rent',
  'Salary',
  'Self Transfer',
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
  StreamSubscription<Map<String, dynamic>>? _creditCardsSub;
  StreamSubscription<Map<String, dynamic>>? _emiPlansSub;
  Timer? _salarySchedulerTimer;

  String _userEmail = '';
  bool _isLoadingExpenses = false;
  bool _isLoadingBanks = false;
  bool _expensesLoadedOnce = false;
  bool _salariesLoadedOnce = false;
  bool _cardsLoadedOnce = false;
  bool _emisLoadedOnce = false;
  bool _isProcessingAutoSalary = false;
  bool _isProcessingAutoCardBill = false;
  bool _isProcessingAutoEmi = false;
  bool _isRestoringBackup = false;
  Future<void> _reminderSyncLock = Future<void>.value();
  String? _errorMessage;

  Map<String, dynamic> _masterBanks = {};
  Map<String, dynamic> _rawExpenseTypes = {};
  Map<String, dynamic> _rawUserBanks = {};
  Map<String, dynamic> _rawExpenses = {};
  Map<String, dynamic> _rawSalaries = {};
  Map<String, dynamic> _rawReminders = {};
  Map<String, dynamic> _rawCreditCards = {};
  Map<String, dynamic> _rawEmiPlans = {};

  List<UserBankItem> _userBanks = [];
  List<ExpenseItem> _expenses = [];
  List<SalarySchedule> _salaries = [];
  List<ReminderItem> _reminders = [];
  List<CreditCardItem> _creditCards = [];
  List<EmiPlan> _emiPlans = [];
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
  List<CreditCardItem> get creditCards => _creditCards;
  List<EmiPlan> get emiPlans => _emiPlans;
  int get activeRemindersCount =>
      _reminders.where((r) => r.isActive && !r.isExpiredAt(DateTime.now())).length;
  String? get selectedBankId => _selectedBankId;

  CreditCardItem? creditCardById(String? cardId) {
    if (cardId == null || cardId.isEmpty) return null;
    for (final c in _creditCards) {
      if (c.id == cardId) return c;
    }
    return null;
  }

  CreditCardLedger cardLedger(CreditCardItem card, {DateTime? chargesBeforeOrOn}) {
    return CreditCardLedger.computeForCard(
      card: card,
      expenses: _expenses,
      chargesBeforeOrOn: chargesBeforeOrOn,
      fallbackBankId: primaryBank?.bankId,
    );
  }

  double get totalCreditOutstanding => _creditCards.fold<double>(
        0.0,
        (sum, c) => sum + cardLedger(c).outstanding,
      );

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
      checkAndProcessDueEmis().then((_) => checkAndProcessDueCreditCards());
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
    _creditCardsSub?.cancel();
    _emiPlansSub?.cancel();
    _salarySchedulerTimer?.cancel();

    _userEmail = email;
    _rawUserBanks = {};
    _rawExpenses = {};
    _rawSalaries = {};
    _rawReminders = {};
    _rawCreditCards = {};
    _rawEmiPlans = {};
    _userBanks = [];
    _expenses = [];
    _salaries = [];
    _reminders = [];
    _creditCards = [];
    _emiPlans = [];
    _selectedBankId = null;
    _errorMessage = null;
    _expensesLoadedOnce = false;
    _salariesLoadedOnce = false;
    _cardsLoadedOnce = false;
    _emisLoadedOnce = false;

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
        checkAndProcessDueEmis().then((_) => checkAndProcessDueCreditCards());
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

    _creditCardsSub = _firebaseService
        .streamGetAllData(email, FirebaseConstants.creditCardsCollection)
        .listen(
      (data) {
        _rawCreditCards = data;
        _cardsLoadedOnce = true;
        _rebuildCreditCards();
        checkAndProcessDueCreditCards();
      },
      onError: (_) {},
    );

    _emiPlansSub = _firebaseService
        .streamGetAllData(email, FirebaseConstants.emiPlansCollection)
        .listen(
      (data) {
        _rawEmiPlans = data;
        _emisLoadedOnce = true;
        _rebuildEmiPlans();
        checkAndProcessDueEmis().then((_) => checkAndProcessDueCreditCards());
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

  Future<T> _runReminderSync<T>(Future<T> Function() action) {
    final next = _reminderSyncLock.then((_) => action(), onError: (_) => action());
    _reminderSyncLock = next.then<void>((_) {}, onError: (_) {});
    return next;
  }

  Future<void> _deactivateExpiredReminders() async {
    if (_userEmail.isEmpty || _isRestoringBackup) return;
    await _runReminderSync(() async {
      if (_userEmail.isEmpty || _isRestoringBackup) return;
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
          try {
            await Reminders.scheduleReminderItem(r, requestPermissions: false);
          } catch (_) {}
        }
      }
    });
  }

  /// Returns the single reminder linked to [expenseId], if one exists.
  ReminderItem? reminderForExpense(String expenseId) {
    if (expenseId.isEmpty) return null;
    for (final r in _reminders) {
      if (r.expenseId == expenseId || r.id == expenseId) return r;
    }
    return null;
  }

  Future<void> saveReminder(ReminderItem item) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    // Enforce at most 1 reminder per transaction item
    final expId = item.expenseId;
    if (expId != null && expId.isNotEmpty) {
      final duplicates = _reminders
          .where((r) => (r.expenseId == expId || r.id == expId) && r.id != item.id)
          .toList();
      for (final dup in duplicates) {
        await deleteReminderItem(dup.id);
      }
    }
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

  Future<void> addSelfTransfer({
    required Map<String, dynamic> sourceExpenseData,
    required Map<String, dynamic> targetExpenseData,
  }) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await _firebaseService.addSelfTransferAtomic(
      userEmail: _userEmail,
      sourceExpenseData: sourceExpenseData,
      targetExpenseData: targetExpenseData,
    );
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

  void _rebuildCreditCards() {
    final list = <CreditCardItem>[];
    _rawCreditCards.forEach((docId, value) {
      if (value is Map<String, dynamic>) {
        list.add(CreditCardItem.fromMap(docId, value));
      }
    });
    list.sort((a, b) => a.cardName.toLowerCase().compareTo(b.cardName.toLowerCase()));
    _creditCards = list;
    notifyListeners();
  }

  void _rebuildEmiPlans() {
    final list = <EmiPlan>[];
    _rawEmiPlans.forEach((docId, value) {
      if (value is Map<String, dynamic>) {
        list.add(EmiPlan.fromMap(docId, value));
      }
    });
    list.sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    _emiPlans = list;
    notifyListeners();
  }

  String get _resolvedCardBillCategoryId =>
      _categoryNameToId['Utilities'] ??
      _categoryNameToId['utilities'] ??
      _categoryNameToId[AppConstants.otherCategory] ??
      'other';

  Future<void> saveCreditCard(CreditCardItem card) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await _firebaseService.addData(
      _userEmail,
      card.id,
      card.toMap(),
      FirebaseConstants.creditCardsCollection,
    );
  }

  Future<void> deleteCreditCard(String cardId) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await _firebaseService.deleteExpenseData(
      _userEmail,
      cardId,
      FirebaseConstants.creditCardsCollection,
    );
  }

  Future<void> toggleCreditCardAutoPay(CreditCardItem card, bool enabled) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await _firebaseService.updatedExpenseData(
      _userEmail,
      card.id,
      {'autoPayEnabled': enabled, 'updatedAt': DateTime.now()},
      FirebaseConstants.creditCardsCollection,
    );
  }

  /// Pays a credit card cycle bill (Full, Minimum, or Custom amount) either
  /// early for [cycleMonthKey] (skipping that month's scheduled auto-pay) or on-time.
  Future<void> payCreditCardBill({
    required CreditCardItem card,
    required String cycleMonthKey,
    required double payAmount,
    required String payMode,
    required bool isEarly,
    String? overrideBankId,
  }) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    if (payAmount <= 0) return;

    final ledger = cardLedger(card);
    final fallbackBank = (overrideBankId != null && overrideBankId.isNotEmpty)
        ? overrideBankId
        : (card.defaultSettlementBankId.isNotEmpty
            ? card.defaultSettlementBankId
            : (primaryBank?.bankId ?? _selectedBankId ?? ''));

    final bankAmounts = (overrideBankId != null && overrideBankId.isNotEmpty)
        ? {overrideBankId: payAmount}
        : allocatePaymentAcrossBanks(
            payAmount: payAmount,
            unpaidByBank: ledger.unpaidByBank,
            fallbackBankId: fallbackBank,
          );

    if (bankAmounts.isEmpty) {
      throw StateError('No settlement bank account available.');
    }

    await _firebaseService.settleCreditCardCycleAtomic(
      userEmail: _userEmail,
      card: card,
      cycleMonthKey: cycleMonthKey,
      bankAmounts: bankAmounts,
      categoryId: _resolvedCardBillCategoryId,
      settlementTimestamp: DateTime.now(),
      payMode: payMode,
      isEarly: isEarly,
    );
  }

  Future<void> checkAndProcessDueCreditCards() async {
    if (_userEmail.isEmpty ||
        !_expensesLoadedOnce ||
        !_cardsLoadedOnce ||
        _isProcessingAutoCardBill) {
      return;
    }

    _isProcessingAutoCardBill = true;
    try {
      final now = DateTime.now();
      for (final card in _creditCards) {
        if (!card.isAutoPayDueAt(now)) continue;

        final dueDate = card.dueDateForMonth(now.year, now.month);
        final cycleKey = CreditCardItem.monthKey(dueDate);
        if (card.isCycleSettled(cycleKey)) continue;

        final cutoff = card.statementCutoffForDueDate(dueDate);
        final statementLedger = cardLedger(card, chargesBeforeOrOn: cutoff);
        final totalLedger = cardLedger(card);
        final dueBasis = statementLedger.outstanding > 0
            ? statementLedger.outstanding
            : totalLedger.outstanding;
        if (dueBasis <= 0) continue;

        final payAmount = card.autoPayMode == CreditCardItem.payModeMin
            ? card.computeMinimumPayAmount(dueBasis)
            : dueBasis;
        if (payAmount <= 0) continue;

        final sourceBreakdown = statementLedger.outstanding > 0
            ? statementLedger.unpaidByBank
            : totalLedger.unpaidByBank;
        final fallbackBank = card.defaultSettlementBankId.isNotEmpty
            ? card.defaultSettlementBankId
            : (primaryBank?.bankId ?? _selectedBankId ?? '');
        final bankAmounts = allocatePaymentAcrossBanks(
          payAmount: payAmount,
          unpaidByBank: sourceBreakdown,
          fallbackBankId: fallbackBank,
        );
        if (bankAmounts.isEmpty) continue;

        await _firebaseService.settleCreditCardCycleAtomic(
          userEmail: _userEmail,
          card: card,
          cycleMonthKey: cycleKey,
          bankAmounts: bankAmounts,
          categoryId: _resolvedCardBillCategoryId,
          settlementTimestamp: dueDate,
          payMode: card.autoPayMode,
          isEarly: false,
        );
      }
    } catch (_) {
      // Retry on next lifecycle/stream event
    } finally {
      _isProcessingAutoCardBill = false;
    }
  }

  Future<void> saveEmiPlan(
    EmiPlan plan, {
    bool postFirstInstallmentNow = false,
  }) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await _firebaseService.addData(
      _userEmail,
      plan.id,
      plan.toMap(),
      FirebaseConstants.emiPlansCollection,
    );
    if (postFirstInstallmentNow && plan.paidInstallments < plan.tenureMonths) {
      await postEmiInstallmentNow(plan);
    }
  }

  Future<void> updateEmiPlan(EmiPlan plan) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await _firebaseService.updatedExpenseData(
      _userEmail,
      plan.id,
      plan.copyWith(updatedAt: DateTime.now()).toMap(),
      FirebaseConstants.emiPlansCollection,
    );
  }

  Future<void> deleteEmiPlan(String emiId) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await _firebaseService.deleteExpenseData(
      _userEmail,
      emiId,
      FirebaseConstants.emiPlansCollection,
    );
  }

  Future<void> toggleEmiActive(EmiPlan plan, bool active) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await _firebaseService.updatedExpenseData(
      _userEmail,
      plan.id,
      {'isActive': active, 'updatedAt': DateTime.now()},
      FirebaseConstants.emiPlansCollection,
    );
  }

  Future<void> postEmiInstallmentNow(EmiPlan plan) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    if (plan.isCompleted) return;
    final nextInst = plan.paidInstallments + 1;
    final now = DateTime.now();
    await _firebaseService.postEmiInstallmentAtomic(
      userEmail: _userEmail,
      emi: plan,
      installmentNumber: nextInst,
      postTimestamp: now,
      monthKey: EmiPlan.monthKey(now),
    );
  }

  Future<void> checkAndProcessDueEmis() async {
    if (_userEmail.isEmpty ||
        !_expensesLoadedOnce ||
        !_emisLoadedOnce ||
        _isProcessingAutoEmi) {
      return;
    }

    _isProcessingAutoEmi = true;
    try {
      final now = DateTime.now();
      for (final emi in _emiPlans) {
        if (!emi.isDueAt(now)) continue;
        final nextInst = emi.paidInstallments + 1;
        if (nextInst > emi.tenureMonths) continue;
        final docId = emi.autoExpenseDocId(nextInst);
        final alreadyPosted = _expenses.any((e) => e.id == docId);
        final monthKey = EmiPlan.monthKey(now);
        if (alreadyPosted) {
          await _firebaseService.updatedExpenseData(
            _userEmail,
            emi.id,
            {
              'paidInstallments': nextInst,
              'lastPostedMonth': monthKey,
              'isActive': nextInst < emi.tenureMonths,
              'updatedAt': DateTime.now(),
            },
            FirebaseConstants.emiPlansCollection,
          );
          continue;
        }
        await _firebaseService.postEmiInstallmentAtomic(
          userEmail: _userEmail,
          emi: emi,
          installmentNumber: nextInst,
          postTimestamp: emi.scheduledDateForMonth(now.year, now.month),
          monthKey: monthKey,
        );
      }
    } catch (_) {
      // Retry on next stream/lifecycle tick
    } finally {
      _isProcessingAutoEmi = false;
    }
  }

  Future<Uint8List> exportFullAccountBackupBytes({
    String? themeModeName,
  }) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    final rawCollections = await _firebaseService.fetchAllUserCollections(
      userEmail: _userEmail,
      collectionNames: AccountBackupService.allUserCollections,
    );
    final jsonString = AccountBackupService.encodeBackupJson(
      sourceEmail: _userEmail,
      collections: rawCollections,
      preferences: {
        if (_selectedBankId != null) 'selectedBankId': _selectedBankId,
        if (themeModeName != null) 'themeMode': themeModeName,
      },
    );
    return Uint8List.fromList(utf8.encode(jsonString));
  }

  Future<int> importFullAccountBackup(
    AccountBackupPayload payload, {
    required bool replaceExisting,
  }) async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');

    await ensureNotificationPermissions();

    _isRestoringBackup = true;
    int scheduledCount = 0;
    try {
      if (replaceExisting) {
        await _runReminderSync(() => Reminders.cancelAllReminders());
      }

      await _firebaseService.restoreAllUserCollections(
        userEmail: _userEmail,
        collections: payload.collections,
        collectionNames: AccountBackupService.allUserCollections,
        replaceExisting: replaceExisting,
      );

      final prefBankId = payload.preferences['selectedBankId']?.toString();
      if (prefBankId != null && prefBankId.isNotEmpty) {
        _selectedBankId = prefBankId;
      }

      final restoredReminders =
          payload.collections[FirebaseConstants.remindersCollection] ?? const {};
      scheduledCount = await _runReminderSync(() async {
        int count = 0;
        final now = DateTime.now();
        for (final entry in restoredReminders.entries) {
          final item = ReminderItem.fromMap(entry.key, entry.value);
          if (item.isActive && !item.isExpiredAt(now)) {
            try {
              final ok = await Reminders.scheduleReminderItem(
                item,
                requestPermissions: false,
              );
              if (ok) count++;
            } catch (_) {}
          } else if (item.isActive && item.isExpiredAt(now)) {
            await Reminders.cancelReminder(item.id);
            await _firebaseService.updateDocumentFieldString(
              _userEmail,
              FirebaseConstants.remindersCollection,
              item.id,
              'isActive',
              false,
            );
          }
        }
        return count;
      });
    } finally {
      _isRestoringBackup = false;
    }
    return scheduledCount;
  }

  Future<void> clearLocalNotifications() async {
    await _runReminderSync(() => Reminders.cancelAllReminders());
  }

  Future<void> deleteAllAccountData() async {
    if (_userEmail.isEmpty) throw StateError('User not signed in.');
    await clearLocalNotifications();
    await _firebaseService.deleteAllUserAccountData(
      userEmail: _userEmail,
      collectionNames: AccountBackupService.allUserCollections,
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
    _creditCardsSub?.cancel();
    _emiPlansSub?.cancel();
    super.dispose();
  }
}
