import 'package:flutter/material.dart';
import 'package:flutter_feather_icons/flutter_feather_icons.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/expense_item.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/components/app_icons.dart';
import 'package:mac_track/ui/components/full_screen_modal.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

class ExpenseDetailsDialog extends StatefulWidget {
  final String email;
  final String selectedExpenseId;

  const ExpenseDetailsDialog({
    super.key,
    required this.email,
    required this.selectedExpenseId,
  });

  @override
  ExpenseDetailsDialogState createState() => ExpenseDetailsDialogState();
}

class ExpenseDetailsDialogState extends State<ExpenseDetailsDialog> {
  bool _isFlipped = false;
  bool _isNoteExpanded = false;
  final ScrollController _cardScrollController = ScrollController();

  @override
  void dispose() {
    _cardScrollController.dispose();
    super.dispose();
  }

  void _toggleNoteExpanded() {
    setState(() => _isNoteExpanded = !_isNoteExpanded);
    if (!_isNoteExpanded && _cardScrollController.hasClients) {
      _cardScrollController.jumpTo(0);
    }
  }

  Color _lighten(Color color, [double amount = .05]) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
        .toColor();
  }

  Color _darken(Color color, [double amount = .14]) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withLightness((hsl.lightness - amount).clamp(0.0, 1.0))
        .toColor();
  }

  Color _getBaseColor(String transactionType) {
    switch (transactionType) {
      case AppConstants.transactionTypeDeposit:
        return const Color(0xFF065F46);
      case AppConstants.transactionTypeWithdraw:
        return const Color(0xFF1E293B);
      case AppConstants.transactionTypeTransfer:
        return const Color(0xFF1E3A8A);
      case AppConstants.transactionTypeCreditExpense:
        return const Color(0xFF3730A3);
      default:
        return const Color(0xFF1E293B);
    }
  }

  Future<void> _handleEdit(ExpenseItem item) async {
    Navigator.of(context).pop();
    await openFullScreenModal(context, item.id, item.raw);
  }

  Future<void> _shareReminder(ExpenseItem item) async {
    if (!item.isWithdraw) return;
    final date = DateFormat('dd MMM yyyy').format(item.timestamp);

    final message = '''
Reminder:

Please send ₹${NumberFormat('#,##0.00', 'en_IN').format(item.amount)} for "${item.title}"
Due date: $date

Sent via MacTrack
''';

    await SharePlus.instance.share(ShareParams(text: message));
  }

  Widget _buildFrontCard(
    ThemeData theme,
    ExpenseItem item,
    String bankName,
  ) {
    final formattedCreated = DateFormat('MMM dd, yyyy').format(item.timestamp);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                bankName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: AppColors.white70,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            BankBadge(
              bankName: bankName,
              size: 40,
              onDarkSurface: true,
            ),
          ],
        ),
        const Spacer(),
        Text(
          "₹${NumberFormat('#,##0.00', 'en_IN').format(item.amount)}",
          style: theme.textTheme.displayMedium?.copyWith(
            color: AppColors.white,
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          item.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleLarge?.copyWith(
            color: AppColors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                item.transactionType.toUpperCase(),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              formattedCreated,
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.white70),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.bottomRight,
          child: Text(
            "Tap card for details",
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.white70),
          ),
        ),
      ],
    );
  }

  Widget _buildBackCard(ThemeData theme, ExpenseItem item) {
    final formattedUpdated = item.updatedAt != null
        ? DateFormat('MMM dd, yyyy').format(item.updatedAt!)
        : '-';
    final contactName = item.counterpartyName ?? '';
    final contactPhone = item.counterpartyPhone ?? '';
    final hasCard = item.creditCardName != null && item.creditCardName!.isNotEmpty;
    final hasRef = item.reference != null && item.reference!.isNotEmpty;
    final noteText = (item.note ?? '').trim();
    final collapsedMaxLines = contactPhone.isNotEmpty ? 2 : 3;

    Widget block(String label, String value) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.white70),
          ),
          const SizedBox(height: 2),
          Text(
            value.isEmpty ? "-" : value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyLarge?.copyWith(color: AppColors.white),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: _isNoteExpanded ? MainAxisSize.min : MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: block("Category", item.categoryName)),
            if (hasCard) ...[
              const SizedBox(width: 12),
              Expanded(
                child: block(
                  "Credit Card",
                  item.isCreditExpense
                      ? '${item.creditCardName!} (Due Date)'
                      : item.creditCardName!,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: GestureDetector(
                onTap: item.isWithdraw ? () => _shareReminder(item) : null,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          block("Contact", contactName.isEmpty ? "-" : contactName),
                          if (contactPhone.isNotEmpty)
                            Text(
                              contactPhone,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: AppColors.white70),
                            ),
                        ],
                      ),
                    ),
                    if (contactName.isNotEmpty && item.isWithdraw)
                      const Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: Icon(
                          FeatherIcons.share2,
                          color: AppColors.mintAccent,
                          size: 16,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (hasRef) ...[
              const SizedBox(width: 12),
              Expanded(child: block("Reference", item.reference!)),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(
          "Note",
          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.white70),
        ),
        const SizedBox(height: 2),
        if (noteText.isEmpty)
          Text(
            "-",
            style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.white),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final noteStyle =
                  (theme.textTheme.bodyMedium ?? const TextStyle()).copyWith(
                color: AppColors.white,
                fontSize: 13,
                height: 1.32,
              );
              final painter = TextPainter(
                text: TextSpan(text: noteText, style: noteStyle),
                maxLines: collapsedMaxLines,
                textDirection: Directionality.of(context),
              )..layout(maxWidth: constraints.maxWidth);
              final hasOverflow = painter.didExceedMaxLines;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    noteText,
                    maxLines: _isNoteExpanded ? null : collapsedMaxLines,
                    overflow: _isNoteExpanded
                        ? TextOverflow.visible
                        : TextOverflow.ellipsis,
                    style: noteStyle,
                  ),
                  if (hasOverflow || _isNoteExpanded)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _toggleNoteExpanded,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          _isNoteExpanded ? 'Show less' : 'Show more',
                          style: const TextStyle(
                            color: AppColors.mintAccent,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        if (_isNoteExpanded) const SizedBox(height: 12) else const Spacer(),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Updated: $formattedUpdated',
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.white70),
            ),
            Text(
              "Tap to flip back",
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.white70),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appData = context.watch<AppDataProvider>();
    final item = appData.expenses
        .where((e) => e.id == widget.selectedExpenseId)
        .firstOrNull;

    if (item == null) {
      return CommonDialog(
        title: 'Expense Details',
        cancelText: 'Close',
        body: SizedBox(
          height: 120,
          child: Center(
            child: Text('Transaction not found.', style: theme.textTheme.bodyLarge),
          ),
        ),
      );
    }

    final bankName = appData.bankDisplayName(item.bankId);
    final baseColor = _getBaseColor(item.transactionType);
    final gradientStart = _darken(baseColor, 0.08);
    final gradientEnd = _lighten(baseColor, 0.06);

    final canScrollExpanded = _isFlipped && _isNoteExpanded;

    return CommonDialog(
      title: 'Transaction Details',
      cancelText: 'Close',
      primaryActionText: 'Edit',
      onPrimaryAction: () => _handleEdit(item),
      body: SizedBox(
        width: 520,
        height: 260,
        child: SingleChildScrollView(
          controller: _cardScrollController,
          clipBehavior: canScrollExpanded ? Clip.hardEdge : Clip.none,
          physics: canScrollExpanded
              ? const BouncingScrollPhysics()
              : const NeverScrollableScrollPhysics(),
          child: GestureDetector(
            onTap: () => setState(() {
              _isFlipped = !_isFlipped;
              if (!_isFlipped) {
                _isNoteExpanded = false;
                if (_cardScrollController.hasClients) {
                  _cardScrollController.jumpTo(0);
                }
              }
            }),
            child: TweenAnimationBuilder<double>(
              duration: const Duration(milliseconds: 650),
              curve: Curves.easeInOutCubic,
              tween: Tween<double>(begin: 0, end: _isFlipped ? 1 : 0),
              builder: (context, value, child) {
                final angle = value * 3.1416;
                final isBack = angle > 1.5708;

                return Transform(
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.001)
                    ..rotateY(angle),
                  alignment: Alignment.center,
                  child: Container(
                    height: (isBack && _isNoteExpanded) ? null : 260,
                    constraints: const BoxConstraints(minHeight: 260),
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        colors: [gradientStart, gradientEnd],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.22),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        )
                      ],
                    ),
                    child: isBack
                        ? Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.rotationY(3.1416),
                            child: _buildBackCard(theme, item),
                          )
                        : _buildFrontCard(theme, item, bankName),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
