import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/models/credit_card_item.dart';
import 'package:mac_track/models/emi_plan.dart';
import 'package:mac_track/models/expense_item.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/components/app_icons.dart';
import 'package:mac_track/ui/theme.dart';

String _ordinalCardDay(int day) {
  if (day >= 11 && day <= 13) return '${day}th';
  switch (day % 10) {
    case 1:
      return '${day}st';
    case 2:
      return '${day}nd';
    case 3:
      return '${day}rd';
    default:
      return '${day}th';
  }
}

/// CRED-inspired Credit Card wallet deck + bottom stats, circular actions,
/// and tabbed card activity so there is no dead space below the card.
class CreditCardWalletView extends StatefulWidget {
  final List<CreditCardItem> cards;
  final List<ExpenseItem> expenses;
  final List<EmiPlan> emiPlans;
  final double totalOutstanding;
  final bool isLoading;
  final NumberFormat inr;
  final CreditCardLedger Function(CreditCardItem card) ledgerResolver;
  final String Function(String bankId) bankNameResolver;
  final ValueChanged<CreditCardItem> onPayCard;
  final ValueChanged<CreditCardItem> onEditCard;
  final ValueChanged<CreditCardItem> onDeleteCard;
  final VoidCallback onAddCard;
  final VoidCallback onOpenEmisTab;

  const CreditCardWalletView({
    super.key,
    required this.cards,
    required this.expenses,
    required this.emiPlans,
    required this.totalOutstanding,
    this.isLoading = false,
    required this.inr,
    required this.ledgerResolver,
    required this.bankNameResolver,
    required this.onPayCard,
    required this.onEditCard,
    required this.onDeleteCard,
    required this.onAddCard,
    required this.onOpenEmisTab,
  });

  @override
  State<CreditCardWalletView> createState() => _CreditCardWalletViewState();
}

class _CreditCardWalletViewState extends State<CreditCardWalletView>
    with SingleTickerProviderStateMixin {
  int _activeIndex = 0;
  int _bottomTabIndex = 0; // 0 = RECENT, 1 = EMIS, 2 = PAYMENTS
  final ValueNotifier<double> _dragNotifier = ValueNotifier<double>(0.0);
  late final AnimationController _snapController;
  Animation<double>? _snapAnimation;

  // Cached per-card computations so swipe frames never redo list scans/sorts.
  Map<String, CreditCardLedger> _cachedLedgers = {};
  Map<String, List<ExpenseItem>> _cachedSpends = {};
  Map<String, List<ExpenseItem>> _cachedPayments = {};
  Map<String, List<EmiPlan>> _cachedEmis = {};

  @override
  void initState() {
    super.initState();
    _rebuildCaches();
    _snapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    )..addListener(() {
        if (_snapAnimation != null) {
          _dragNotifier.value = _snapAnimation!.value;
        }
      });
  }

  @override
  void dispose() {
    _snapController.dispose();
    _dragNotifier.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant CreditCardWalletView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.cards.isEmpty) {
      _activeIndex = 0;
    } else if (_activeIndex >= widget.cards.length) {
      _activeIndex = widget.cards.length - 1;
    }
    if (!identical(oldWidget.cards, widget.cards) ||
        !identical(oldWidget.expenses, widget.expenses) ||
        !identical(oldWidget.emiPlans, widget.emiPlans)) {
      _rebuildCaches();
    }
  }

  void _rebuildCaches() {
    final ledgers = <String, CreditCardLedger>{};
    final spends = <String, List<ExpenseItem>>{};
    final payments = <String, List<ExpenseItem>>{};
    final emis = <String, List<EmiPlan>>{};

    for (final card in widget.cards) {
      ledgers[card.id] = widget.ledgerResolver(card);
      spends[card.id] = [];
      payments[card.id] = [];
      emis[card.id] = [];
    }

    for (final tx in widget.expenses) {
      final cid = tx.creditCardId;
      if (cid == null) continue;
      if (tx.isCreditExpense) {
        final list = spends[cid];
        if (list != null && list.length < 6) list.add(tx);
      } else if (tx.isCardBillSettlement) {
        final list = payments[cid];
        if (list != null && list.length < 6) list.add(tx);
      }
    }

    for (final emi in widget.emiPlans) {
      final cid = emi.creditCardId;
      if (cid != null) {
        emis[cid]?.add(emi);
      }
    }

    _cachedLedgers = ledgers;
    _cachedSpends = spends;
    _cachedPayments = payments;
    _cachedEmis = emis;
  }

  void _cycleCard(int step) {
    if (widget.cards.length <= 1) return;
    _dragNotifier.value = 0.0;
    setState(() {
      _activeIndex =
          (_activeIndex + step + widget.cards.length) % widget.cards.length;
    });
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (widget.cards.length <= 1) return;
    if (_snapController.isAnimating) _snapController.stop();
    _dragNotifier.value =
        (_dragNotifier.value + (details.delta.dy / 160.0)).clamp(-1.0, 1.0);
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    if (widget.cards.length <= 1) return;
    final currentDrag = _dragNotifier.value;
    final velocity = details.primaryVelocity ?? 0.0;
    if (currentDrag > 0.22 || velocity > 260) {
      _animateSnapTo(1.0, onComplete: () => _cycleCard(1));
    } else if (currentDrag < -0.22 || velocity < -260) {
      _animateSnapTo(-1.0, onComplete: () => _cycleCard(-1));
    } else {
      _animateSnapTo(0.0);
    }
  }

  void _animateSnapTo(double target, {VoidCallback? onComplete}) {
    final start = _dragNotifier.value;
    _snapAnimation = Tween<double>(begin: start, end: target).animate(
      CurvedAnimation(parent: _snapController, curve: Curves.easeOutCubic),
    );
    _snapController.forward(from: 0.0).whenComplete(() {
      if (!mounted) return;
      if (onComplete != null) {
        onComplete();
      } else {
        _dragNotifier.value = 0.0;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final cards = widget.cards;

    double totalLimit = 0;
    for (final c in cards) {
      totalLimit += c.monthlyLimit;
    }
    final overallUsedPct = totalLimit > 0
        ? (widget.totalOutstanding / totalLimit * 100.0).clamp(0.0, 999.0)
        : 0.0;

    if (cards.isEmpty) {
      return Column(
        children: [
          _buildSummaryHeader(theme, custom, overallUsedPct, totalLimit),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: custom?.cardBackgroundColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: custom?.cardBorderColor ?? Colors.grey,
                width: 0.7,
              ),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.credit_card_outlined,
                  size: 42,
                  color: AppColors.neonInflow,
                ),
                const SizedBox(height: 10),
                Text('No credit cards added yet', style: theme.textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'Add bank cards, Swiggy cards, or fuel cards to see your CRED-style wallet stack.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      );
    }

    final activeCard = cards[_activeIndex];
    final activeLedger =
        _cachedLedgers[activeCard.id] ?? widget.ledgerResolver(activeCard);
    final now = DateTime.now();
    final dueDate = _upcomingCycleDueDate(activeCard, now);
    final dueKey = CreditCardItem.monthKey(dueDate);
    final isSettled = activeCard.isCycleSettled(dueKey);
    final isEarlyPaid = activeCard.isCycleEarlyPaid(dueKey);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSummaryHeader(theme, custom, overallUsedPct, totalLimit),
        const SizedBox(height: 14),
        _buildWalletDeck(theme, custom, cards, now),
        const SizedBox(height: 14),
        _buildMetricsStrip(
          theme,
          custom,
          activeCard,
          activeLedger,
          dueDate,
          isSettled,
          isEarlyPaid,
        ),
        const SizedBox(height: 14),
        _buildQuickActionsRow(theme, custom, activeCard),
        const SizedBox(height: 16),
        _buildBottomActivityTabs(theme, custom, activeCard),
      ],
    );
  }

  Widget _buildSummaryHeader(
    ThemeData theme,
    AppThemeExtension? custom,
    double usedPct,
    double totalLimit,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          colors: [Color(0xFF0A0D14), Color(0xFF131824)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.1),
          width: 0.7,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TOTAL CREDIT DUE',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                  ),
                ),
                const SizedBox(height: 3),
                if (widget.isLoading)
                  const _SkeletonBar(
                    width: 118,
                    height: 24,
                    onDark: true,
                  )
                else
                  Text(
                    widget.inr.format(widget.totalOutstanding),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                const SizedBox(height: 2),
                Text(
                  totalLimit > 0
                      ? 'used ${usedPct.toStringAsFixed(1)}% • info limit ${widget.inr.format(totalLimit)}'
                      : '${widget.cards.length} card${widget.cards.length == 1 ? '' : 's'} in wallet',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.mintAccent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: widget.onAddCard,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            icon: const Icon(Icons.add_card_rounded, size: 17),
            label: const Text('Add Card'),
          ),
        ],
      ),
    );
  }

  Widget _buildWalletDeck(
    ThemeData theme,
    AppThemeExtension? custom,
    List<CreditCardItem> cards,
    DateTime now,
  ) {
    final hasMultiple = cards.length > 1;
    final visibleDepthCount = math.min(cards.length, 3);
    const double cardHeight = 200.0;
    final double stackHeadroom = hasMultiple ? (visibleDepthCount - 1) * 16.0 : 0.0;
    final double deckHeight = cardHeight + stackHeadroom + (hasMultiple ? 36.0 : 0.0);

    // Order from back-most depth down to active front card (0).
    final renderIndices = <int>[];
    for (int d = visibleDepthCount - 1; d >= 0; d--) {
      renderIndices.add(d);
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: hasMultiple ? _onVerticalDragUpdate : null,
      onVerticalDragEnd: hasMultiple ? _onVerticalDragEnd : null,
      child: SizedBox(
        width: double.infinity,
        height: deckHeight,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Positioned.fill(
              bottom: hasMultiple ? 18 : 0,
              child: ClipRect(
                child: RepaintBoundary(
                  child: ValueListenableBuilder<double>(
                    valueListenable: _dragNotifier,
                    builder: (context, dragVal, _) {
                      final downP = dragVal.clamp(0.0, 1.0);
                      final upP = (-dragVal).clamp(0.0, 1.0);
                      return Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.topCenter,
                        children: [
                          for (final depth in renderIndices)
                            _buildPositionedDeckCard(
                              cards: cards,
                              depth: depth,
                              downP: downP,
                              upP: upP,
                              stackHeadroom: stackHeadroom,
                              now: now,
                            ),
                          if (hasMultiple && upP > 0.001)
                            _buildIncomingPrevCard(
                              cards: cards,
                              upP: upP,
                              stackHeadroom: stackHeadroom,
                              now: now,
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
            if (hasMultiple)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _buildWalletPocketLip(theme, custom, cards),
              ),
          ],
        ),
      ),
    );
  }

  DateTime _upcomingCycleDueDate(CreditCardItem card, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final thisMonthDue = card.dueDateForMonth(now.year, now.month);
    if (!thisMonthDue.isBefore(today)) return thisMonthDue;
    final nextMonth = DateTime(now.year, now.month + 1, 1);
    return card.dueDateForMonth(nextMonth.year, nextMonth.month);
  }

  Widget _buildCardFrame({
    required List<CreditCardItem> cards,
    required int cardIdx,
    required DateTime now,
    required bool interactive,
  }) {
    final card = cards[cardIdx];
    final ledger = _cachedLedgers[card.id] ?? widget.ledgerResolver(card);
    final dueDate = _upcomingCycleDueDate(card, now);
    final dueKey = CreditCardItem.monthKey(dueDate);
    return RepaintBoundary(
      child: AbsorbPointer(
        absorbing: !interactive,
        child: _LuxuryFlipCreditCard(
          key: ValueKey('wallet_card_${card.id}'),
          card: card,
          cardIndex: cardIdx,
          outstanding: ledger.outstanding,
          isLoading: widget.isLoading,
          dueDate: dueDate,
          isSettled: card.isCycleSettled(dueKey),
          isEarlyPaid: card.isCycleEarlyPaid(dueKey),
          settlementBankName: card.defaultSettlementBankId.isNotEmpty
              ? widget.bankNameResolver(card.defaultSettlementBankId)
              : 'Auto-matched Bank',
          inr: widget.inr,
          onPayPressed: () => widget.onPayCard(card),
          onEditPressed: () => widget.onEditCard(card),
          onDeletePressed: () => widget.onDeleteCard(card),
        ),
      ),
    );
  }

  Widget _buildIncomingPrevCard({
    required List<CreditCardItem> cards,
    required double upP,
    required double stackHeadroom,
    required DateTime now,
  }) {
    final prevIdx = (_activeIndex - 1 + cards.length) % cards.length;
    final topOffset = stackHeadroom + ((1.0 - upP) * 165.0);
    final scale = 0.88 + (0.12 * upP);
    final opacity = (0.35 + (0.65 * upP)).clamp(0.0, 1.0);

    return Positioned(
      top: topOffset,
      left: 0,
      right: 0,
      child: Opacity(
        opacity: opacity,
        child: Transform.scale(
          scale: scale,
          alignment: Alignment.topCenter,
          child: _buildCardFrame(
            cards: cards,
            cardIdx: prevIdx,
            now: now,
            interactive: false,
          ),
        ),
      ),
    );
  }

  Widget _buildPositionedDeckCard({
    required List<CreditCardItem> cards,
    required int depth,
    required double downP,
    required double upP,
    required double stackHeadroom,
    required DateTime now,
  }) {
    final cardIdx = (_activeIndex + depth) % cards.length;

    double topOffset = stackHeadroom - (depth * 16.0);
    double scale = 1.0 - (depth * 0.045);
    double opacity = 1.0 - (depth * 0.14);

    if (depth == 0) {
      topOffset += downP * 165.0;
      scale -= downP * 0.12;
      opacity -= downP * 0.65;
      if (upP > 0) {
        topOffset -= upP * 16.0;
        scale -= upP * 0.045;
        opacity -= upP * 0.14;
      }
    } else {
      topOffset += downP * 16.0;
      scale += downP * 0.045;
      opacity = (opacity + downP * 0.14).clamp(0.0, 1.0);
      if (upP > 0) {
        topOffset -= upP * 16.0;
        scale -= upP * 0.045;
        opacity = (opacity - upP * 0.14).clamp(0.0, 1.0);
      }
    }

    return Positioned(
      top: topOffset.clamp(-24.0, 340.0),
      left: 0,
      right: 0,
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: scale.clamp(0.82, 1.0),
          alignment: Alignment.topCenter,
          child: GestureDetector(
            onTap: depth == 0
                ? null
                : () {
                    _dragNotifier.value = 0.0;
                    setState(() => _activeIndex = cardIdx);
                  },
            child: _buildCardFrame(
              cards: cards,
              cardIdx: cardIdx,
              now: now,
              interactive: depth == 0,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWalletPocketLip(
    ThemeData theme,
    AppThemeExtension? custom,
    List<CreditCardItem> cards,
  ) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF090C12),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.14),
          width: 0.7,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.swipe_vertical_rounded, size: 14, color: Colors.white60),
          const SizedBox(width: 6),
          Text(
            'Swipe card • ${_activeIndex + 1}/${cards.length}',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(cards.length, (i) {
              final selected = i == _activeIndex;
              return GestureDetector(
                onTap: () {
                  _dragNotifier.value = 0.0;
                  setState(() => _activeIndex = i);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.only(left: 5),
                  width: selected ? 18 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.neonInflow
                        : Colors.white.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsStrip(
    ThemeData theme,
    AppThemeExtension? custom,
    CreditCardItem card,
    CreditCardLedger ledger,
    DateTime dueDate,
    bool isSettled,
    bool isEarlyPaid,
  ) {
    final hasLimit = card.monthlyLimit > 0;
    final available = hasLimit
        ? math.max(0.0, card.monthlyLimit - ledger.outstanding)
        : 0.0;
    final usedPct = hasLimit
        ? (ledger.outstanding / card.monthlyLimit * 100.0).clamp(0.0, 999.0)
        : 0.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: custom?.cardBackgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: custom?.cardBorderColor ?? Colors.grey,
          width: 0.7,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _metricCell(
              theme,
              label: 'INFO LIMIT',
              value: hasLimit ? widget.inr.format(card.monthlyLimit) : 'Not Set',
            ),
          ),
          Container(
            width: 0.7,
            height: 28,
            color: custom?.cardBorderColor ?? Colors.grey.shade300,
          ),
          Expanded(
            child: _metricCell(
              theme,
              label: hasLimit ? 'AVAILABLE (${usedPct.toStringAsFixed(0)}%)' : 'CARD USED',
              value: hasLimit
                  ? widget.inr.format(available)
                  : widget.inr.format(ledger.outstanding),
              accent: hasLimit ? AppColors.secondaryGreen : null,
            ),
          ),
          Container(
            width: 0.7,
            height: 28,
            color: custom?.cardBorderColor ?? Colors.grey.shade300,
          ),
          Expanded(
            child: _metricCell(
              theme,
              label: 'BILL STATUS',
              value: isSettled
                  ? (isEarlyPaid ? 'Paid Early' : 'Bill Paid')
                  : (ledger.outstanding <= 0
                      ? 'No Due • ${DateFormat('dd MMM').format(dueDate)}'
                      : 'Due ${DateFormat('dd MMM').format(dueDate)}'),
              accent: isSettled || ledger.outstanding <= 0
                  ? AppColors.secondaryGreen
                  : AppColors.amber,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricCell(
    ThemeData theme, {
    required String label,
    required String value,
    Color? accent,
  }) {
    return Column(
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 3),
        if (widget.isLoading)
          const _SkeletonBar(width: 58, height: 15)
        else
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
      ],
    );
  }

  Widget _buildQuickActionsRow(
    ThemeData theme,
    AppThemeExtension? custom,
    CreditCardItem card,
  ) {
    Widget actionCircle({
      required IconData icon,
      required String label,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: custom?.cardBackgroundColor,
                    border: Border.all(
                      color: custom?.cardBorderColor ?? Colors.grey,
                      width: 0.9,
                    ),
                  ),
                  child: Icon(icon, size: 20, color: theme.iconTheme.color),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        actionCircle(
          icon: Icons.payment_rounded,
          label: 'pay bill',
          onTap: () => widget.onPayCard(card),
        ),
        actionCircle(
          icon: Icons.event_repeat_rounded,
          label: 'card emis',
          onTap: widget.onOpenEmisTab,
        ),
        actionCircle(
          icon: Icons.tune_rounded,
          label: 'card setup',
          onTap: () => widget.onEditCard(card),
        ),
        actionCircle(
          icon: Icons.add_card_rounded,
          label: 'add card',
          onTap: widget.onAddCard,
        ),
      ],
    );
  }

  Widget _buildBottomActivityTabs(
    ThemeData theme,
    AppThemeExtension? custom,
    CreditCardItem card,
  ) {
    final recentSpends = _cachedSpends[card.id] ?? const [];
    final cardPayments = _cachedPayments[card.id] ?? const [];
    final linkedEmis = _cachedEmis[card.id] ?? const [];

    Widget tabButton(int idx, String label) {
      final selected = _bottomTabIndex == idx;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _bottomTabIndex = idx),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: selected
                      ? AppColors.secondaryGreen
                      : (custom?.cardBorderColor ?? Colors.grey.shade300),
                  width: selected ? 2.0 : 0.6,
                ),
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                letterSpacing: 0.7,
                color: selected ? AppColors.secondaryGreen : null,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: custom?.cardBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: custom?.cardBorderColor ?? Colors.grey,
          width: 0.7,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              tabButton(0, 'RECENT'),
              tabButton(1, 'EMIS (${linkedEmis.length})'),
              tabButton(2, 'PAYMENTS'),
            ],
          ),
          if (_bottomTabIndex == 0)
            _buildTxList(theme, recentSpends, 'No spends on ${card.cardName} yet')
          else if (_bottomTabIndex == 1)
            _buildLinkedEmisList(theme, linkedEmis, card)
          else
            _buildTxList(theme, cardPayments, 'No bill payments recorded yet'),
        ],
      ),
    );
  }

  Widget _buildTxList(
    ThemeData theme,
    List<ExpenseItem> items,
    String emptyMessage,
  ) {
    if (widget.isLoading) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          children: List.generate(
            3,
            (i) => Padding(
              padding: EdgeInsets.only(bottom: i < 2 ? 12 : 0),
              child: const Row(
                children: [
                  _SkeletonBar(width: 32, height: 32, radius: 16),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SkeletonBar(width: 120, height: 13),
                        SizedBox(height: 5),
                        _SkeletonBar(width: 80, height: 10),
                      ],
                    ),
                  ),
                  _SkeletonBar(width: 54, height: 14),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
        child: Center(
          child: Text(emptyMessage, style: theme.textTheme.bodySmall),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 14),
            Row(
              children: [
                CategoryIconBadge(categoryName: items[i].categoryName, size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        items[i].title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${widget.bankNameResolver(items[i].bankId)} • ${DateFormat('dd MMM yy').format(items[i].timestamp)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Text(
                  widget.inr.format(items[i].amount),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: items[i].isCardBillSettlement
                        ? AppColors.secondaryGreen
                        : null,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLinkedEmisList(
    ThemeData theme,
    List<EmiPlan> emis,
    CreditCardItem card,
  ) {
    if (emis.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
        child: Center(
          child: Text(
            'No EMIs assigned to ${card.cardName}',
            style: theme.textTheme.bodySmall,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        children: [
          for (int i = 0; i < emis.length; i++) ...[
            if (i > 0) const Divider(height: 14),
            Row(
              children: [
                CategoryIconBadge(categoryName: emis[i].categoryName, size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        emis[i].title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${emis[i].paidInstallments}/${emis[i].tenureMonths} paid • ${_ordinalCardDay(emis[i].dayOfMonth)} monthly',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Text(
                  '${widget.inr.format(emis[i].monthlyAmount)}/mo',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CardAmbientPalette {
  final Color baseStart;
  final Color baseEnd;
  final Color glowColor;
  final Color chipAccent;

  const _CardAmbientPalette({
    required this.baseStart,
    required this.baseEnd,
    required this.glowColor,
    required this.chipAccent,
  });
}

class _LuxuryFlipCreditCard extends StatefulWidget {
  final CreditCardItem card;
  final int cardIndex;
  final double outstanding;
  final bool isLoading;
  final DateTime dueDate;
  final bool isSettled;
  final bool isEarlyPaid;
  final String settlementBankName;
  final NumberFormat inr;
  final VoidCallback onPayPressed;
  final VoidCallback onEditPressed;
  final VoidCallback onDeletePressed;

  const _LuxuryFlipCreditCard({
    super.key,
    required this.card,
    required this.cardIndex,
    required this.outstanding,
    this.isLoading = false,
    required this.dueDate,
    required this.isSettled,
    required this.isEarlyPaid,
    required this.settlementBankName,
    required this.inr,
    required this.onPayPressed,
    required this.onEditPressed,
    required this.onDeletePressed,
  });

  @override
  State<_LuxuryFlipCreditCard> createState() => _LuxuryFlipCreditCardState();
}

class _LuxuryFlipCreditCardState extends State<_LuxuryFlipCreditCard> {
  bool _isFlipped = false;

  static const _palettes = <_CardAmbientPalette>[
    _CardAmbientPalette(
      baseStart: Color(0xFF090B10),
      baseEnd: Color(0xFF151722),
      glowColor: Color(0xFFDB2777), // CRED magenta radial glow
      chipAccent: Color(0xFFFDE68A),
    ),
    _CardAmbientPalette(
      baseStart: Color(0xFF0A1416),
      baseEnd: Color(0xFF0F262A),
      glowColor: Color(0xFF00F5D4), // mint/aqua obsidian glow
      chipAccent: Color(0xFFA7F3D0),
    ),
    _CardAmbientPalette(
      baseStart: Color(0xFF14110A),
      baseEnd: Color(0xFF211B11),
      glowColor: Color(0xFFF59E0B), // warm gold obsidian glow
      chipAccent: Color(0xFFFDE68A),
    ),
    _CardAmbientPalette(
      baseStart: Color(0xFF110D1A),
      baseEnd: Color(0xFF1E1630),
      glowColor: Color(0xFF8B5CF6), // deep violet glow
      chipAccent: Color(0xFFE9D5FF),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = _palettes[widget.cardIndex % _palettes.length];

    return GestureDetector(
      onTap: () => setState(() => _isFlipped = !_isFlipped),
      child: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 620),
        curve: Curves.easeInOutCubic,
        tween: Tween<double>(begin: 0.0, end: _isFlipped ? 1.0 : 0.0),
        builder: (context, value, _) {
          final angle = value * math.pi;
          final showBack = angle > (math.pi / 2);

          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(angle),
            child: Container(
              width: double.infinity,
              height: 200,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  colors: [palette.baseStart, palette.baseEnd],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.16),
                  width: 0.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.36),
                    blurRadius: 18,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(
                  children: [
                    // Ambient CRED-style radial highlight glow
                    Positioned(
                      right: -24,
                      top: -20,
                      width: 210,
                      height: 210,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                palette.glowColor.withValues(alpha: 0.34),
                                palette.glowColor.withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    showBack
                        ? Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.rotationY(math.pi),
                            child: _buildBack(context),
                          )
                        : _buildFront(context, palette),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFront(BuildContext context, _CardAmbientPalette palette) {
    final daysLeft = widget.dueDate
        .difference(DateTime(
          DateTime.now().year,
          DateTime.now().month,
          DateTime.now().day,
        ))
        .inDays;
    final dueSubtitle = widget.isSettled
        ? (widget.isEarlyPaid ? 'PAID EARLY' : 'BILL PAID')
        : widget.outstanding <= 0
            ? 'NO BILL DUE'
            : (daysLeft == 0
                ? 'DUE TODAY'
                : (daysLeft > 0
                    ? 'DUE IN $daysLeft DAYS'
                    : 'DUE ${DateFormat('dd MMM').format(widget.dueDate).toUpperCase()}'));

    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      Icons.credit_card_rounded,
                      color: palette.chipAccent,
                      size: 18,
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        widget.card.issuerName.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (widget.isLoading)
                    const _SkeletonBar(
                      width: 84,
                      height: 22,
                      onDark: true,
                    )
                  else
                    Text(
                      widget.inr.format(widget.outstanding),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    dueSubtitle,
                    style: TextStyle(
                      color: widget.isSettled
                          ? AppColors.mintAccent
                          : Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 34,
                height: 24,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  gradient: LinearGradient(
                    colors: [
                      palette.chipAccent,
                      palette.chipAccent.withValues(alpha: 0.55),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.wifi_rounded,
                size: 17,
                color: Colors.white.withValues(alpha: 0.6),
              ),
            ],
          ),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.card.cardName.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tap card to flip',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  onTap: widget.onPayPressed,
                  borderRadius: BorderRadius.circular(10),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                    child: Text(
                      'Pay now',
                      style: TextStyle(
                        color: Color(0xFF0A0D14),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBack(BuildContext context) {
    final autoLabel = widget.card.autoPayEnabled
        ? 'Auto (${widget.card.autoPayMode == CreditCardItem.payModeMin ? 'Min ${widget.card.minPayPercent.toStringAsFixed(0)}%' : 'Full Pay'})'
        : 'Manual Pay';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          height: 26,
          color: Colors.black.withValues(alpha: 0.55),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _backMeta(
                        'Bill Gen Date',
                        '${_ordinalCardDay(widget.card.billGenDay)} Monthly',
                      ),
                    ),
                    Expanded(
                      child: _backMeta(
                        'Last / Due Date',
                        '${_ordinalCardDay(widget.card.dueDay)} Monthly',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _backMeta(
                        'Settlement Bank',
                        widget.settlementBankName,
                      ),
                    ),
                    Expanded(
                      child: _backMeta('Repayment Mode', autoLabel),
                    ),
                  ],
                ),
                const Spacer(),
                // Clean icon/outline-only actions with NO filled background button & NO Pay button
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: widget.onEditPressed,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text(
                        'Edit',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    TextButton.icon(
                      onPressed: widget.onDeletePressed,
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFFDA4AF),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 16),
                      label: const Text(
                        'Delete',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Spacer(),
                    const Text(
                      'Tap to flip',
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _backMeta(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white60, fontSize: 10.5),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _SkeletonBar extends StatefulWidget {
  final double width;
  final double height;
  final double radius;
  final bool onDark;

  const _SkeletonBar({
    required this.width,
    required this.height,
    this.radius = 6,
    this.onDark = false,
  });

  @override
  State<_SkeletonBar> createState() => _SkeletonBarState();
}

class _SkeletonBarState extends State<_SkeletonBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkTheme =
        widget.onDark || Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, _) {
        final alpha = 0.08 + (_pulseController.value * 0.14);
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: (isDarkTheme ? Colors.white : Colors.black)
                .withValues(alpha: alpha),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

