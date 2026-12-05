import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/models/expense_item.dart';
import 'package:mac_track/utils/report_analytics.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

class ReportExportService {
  static final NumberFormat _inrPdf =
      NumberFormat.currency(locale: 'en_IN', symbol: 'INR ', decimalDigits: 2);
  static final DateFormat _dateFmt = DateFormat('dd MMM yyyy');
  static final DateFormat _fileStamp = DateFormat('yyyyMMdd_HHmm');

  Future<Uint8List> generatePdfReportBytes({
    required List<ExpenseItem> transactions,
    required ReportSummary summary,
    required String periodLabel,
    required String bankLabel,
    required String userEmail,
    required String Function(String bankId) bankNameResolver,
    List<CreditCardReportRow> creditCardRows = const [],
    List<EmiReportRow> emiRows = const [],
    String? cardFilterLabel,
  }) async {
    final pdf = pw.Document(
      title: 'MacTrack Financial Report - $periodLabel',
      author: userEmail.isNotEmpty ? userEmail : 'MacTrack',
    );

    const accent = PdfColor.fromInt(0xFF059669);
    const darkInk = PdfColor.fromInt(0xFF111827);
    const mutedInk = PdfColor.fromInt(0xFF4B5563);
    const borderClr = PdfColor.fromInt(0xFFE5E7EB);
    const altRowClr = PdfColor.fromInt(0xFFF9FAFB);
    const dangerClr = PdfColor.fromInt(0xFFDC2626);

    final generatedOn = DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now());

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 32),
        header: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 10),
          margin: const pw.EdgeInsets.only(bottom: 14),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: borderClr, width: 1),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'MacTrack Financial Statement',
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                      color: darkInk,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    cardFilterLabel != null && cardFilterLabel.isNotEmpty
                        ? 'Account: $bankLabel   |   Card: $cardFilterLabel   |   Period: $periodLabel'
                        : 'Account: $bankLabel   |   Period: $periodLabel',
                    style: const pw.TextStyle(fontSize: 9.5, color: mutedInk),
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  if (userEmail.isNotEmpty)
                    pw.Text(
                      userEmail,
                      style: const pw.TextStyle(fontSize: 9, color: mutedInk),
                    ),
                  pw.Text(
                    'Generated: $generatedOn',
                    style: const pw.TextStyle(fontSize: 8.5, color: mutedInk),
                  ),
                ],
              ),
            ],
          ),
        ),
        footer: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: borderClr, width: 0.8),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'MacTrack Personal Finance Report',
                style: const pw.TextStyle(fontSize: 8.5, color: mutedInk),
              ),
              pw.Text(
                'Page ${context.pageNumber} of ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 8.5, color: mutedInk),
              ),
            ],
          ),
        ),
        build: (context) => [
          // Executive KPI Summary Row
          pw.Row(
            children: [
              _kpiBox(
                'Total Inflow',
                _inrPdf.format(summary.totalInflow),
                '${summary.inflowCount} credits',
                accent,
                borderClr,
              ),
              pw.SizedBox(width: 8),
              _kpiBox(
                'Total Outflow',
                _inrPdf.format(summary.totalOutflow),
                '${summary.outflowCount} debits',
                dangerClr,
                borderClr,
              ),
              pw.SizedBox(width: 8),
              _kpiBox(
                'Net Cashflow',
                _inrPdf.format(summary.netCashflow),
                'Savings: ${summary.savingsRatePercent.toStringAsFixed(1)}%',
                summary.netCashflow >= 0 ? accent : dangerClr,
                borderClr,
              ),
              pw.SizedBox(width: 8),
              _kpiBox(
                'Avg Spend / Txn',
                _inrPdf.format(summary.averageOutflow),
                '${summary.transactionCount} total txns',
                darkInk,
                borderClr,
              ),
            ],
          ),
          if (creditCardRows.isNotEmpty ||
              emiRows.isNotEmpty ||
              summary.totalCreditSpend > 0 ||
              summary.totalEmiSpend > 0) ...[
            pw.SizedBox(height: 8),
            pw.Row(
              children: [
                _kpiBox(
                  'Credit Card Spend',
                  _inrPdf.format(summary.totalCreditSpend),
                  '${summary.creditSpendCount} card txns',
                  const PdfColor.fromInt(0xFF7C3AED),
                  borderClr,
                ),
                pw.SizedBox(width: 8),
                _kpiBox(
                  'Card Outstanding',
                  _inrPdf.format(
                    creditCardRows.fold<double>(0, (s, c) => s + c.outstanding),
                  ),
                  '${creditCardRows.length} card${creditCardRows.length == 1 ? '' : 's'}',
                  const PdfColor.fromInt(0xFF7C3AED),
                  borderClr,
                ),
                pw.SizedBox(width: 8),
                _kpiBox(
                  'Monthly EMI Burden',
                  _inrPdf.format(
                    emiRows
                        .where((e) => e.isActive)
                        .fold<double>(0, (s, e) => s + e.monthlyAmount),
                  ),
                  '${emiRows.where((e) => e.isActive).length} active EMIs',
                  darkInk,
                  borderClr,
                ),
                pw.SizedBox(width: 8),
                _kpiBox(
                  'Remaining EMI Total',
                  _inrPdf.format(
                    emiRows.fold<double>(0, (s, e) => s + e.remainingAmount),
                  ),
                  'Period EMI: ${_inrPdf.format(summary.totalEmiSpend)}',
                  darkInk,
                  borderClr,
                ),
              ],
            ),
          ],
          pw.SizedBox(height: 18),

          // Credit Cards Summary
          if (creditCardRows.isNotEmpty) ...[
            pw.Text(
              'Credit Cards Summary (${creditCardRows.length})',
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: darkInk,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: borderClr, width: 0.6),
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF3F4F6)),
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 8.5,
                color: darkInk,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.5, color: darkInk),
              cellPadding:
                  const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerRight,
                3: pw.Alignment.centerRight,
                4: pw.Alignment.centerRight,
                5: pw.Alignment.center,
              },
              headers: const [
                'Card',
                'Issuer',
                'Limit',
                'Period Spend',
                'Outstanding',
                'Due / Auto-Pay',
              ],
              data: creditCardRows
                  .map((c) => [
                        c.cardName,
                        c.issuerName,
                        c.monthlyLimit > 0
                            ? _inrPdf.format(c.monthlyLimit)
                            : '-',
                        _inrPdf.format(c.periodSpend),
                        _inrPdf.format(c.outstanding),
                        'Day ${c.dueDay} (${c.autoPayEnabled ? 'Auto' : 'Manual'})',
                      ])
                  .toList(),
            ),
            pw.SizedBox(height: 18),
          ],

          // EMI Plans Summary
          if (emiRows.isNotEmpty) ...[
            pw.Text(
              'EMI Plans Summary (${emiRows.length})',
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: darkInk,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: borderClr, width: 0.6),
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF3F4F6)),
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 8.5,
                color: darkInk,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.5, color: darkInk),
              cellPadding:
                  const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.center,
                3: pw.Alignment.centerRight,
                4: pw.Alignment.centerRight,
                5: pw.Alignment.center,
              },
              headers: const [
                'EMI Plan',
                'Account / Card',
                'Progress',
                'Monthly EMI',
                'Remaining',
                'Status',
              ],
              data: emiRows
                  .map((e) => [
                        e.title,
                        e.accountLabel,
                        '${e.paidInstallments}/${e.tenureMonths}',
                        _inrPdf.format(e.monthlyAmount),
                        _inrPdf.format(e.remainingAmount),
                        e.paidInstallments >= e.tenureMonths
                            ? 'Completed'
                            : (e.isActive ? 'Active' : 'Paused'),
                      ])
                  .toList(),
            ),
            pw.SizedBox(height: 18),
          ],

          // Category Breakdown
          if (summary.categoryBreakdown.isNotEmpty) ...[
            pw.Text(
              'Category-wise Expense Breakdown',
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: darkInk,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: borderClr, width: 0.6),
              headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF3F4F6)),
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
                color: darkInk,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9, color: darkInk),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerRight,
                2: pw.Alignment.centerRight,
                3: pw.Alignment.centerRight,
              },
              headers: const ['Category', 'Transactions', 'Amount', 'Share'],
              data: summary.categoryBreakdown
                  .map((c) => [
                        c.categoryName,
                        c.count.toString(),
                        _inrPdf.format(c.amount),
                        '${c.percentage.toStringAsFixed(1)}%',
                      ])
                  .toList(),
            ),
            pw.SizedBox(height: 18),
          ],

          // Monthly Summary (if more than 1 month)
          if (summary.monthlyBreakdown.length > 1) ...[
            pw.Text(
              'Monthly Cashflow Summary',
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: darkInk,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: borderClr, width: 0.6),
              headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF3F4F6)),
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
                color: darkInk,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9, color: darkInk),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerRight,
                2: pw.Alignment.centerRight,
                3: pw.Alignment.centerRight,
                4: pw.Alignment.centerRight,
              },
              headers: const ['Month', 'Txns', 'Inflow', 'Outflow', 'Net'],
              data: summary.monthlyBreakdown
                  .map((m) => [
                        m.label,
                        m.count.toString(),
                        _inrPdf.format(m.inflow),
                        _inrPdf.format(m.outflow),
                        _inrPdf.format(m.net),
                      ])
                  .toList(),
            ),
            pw.SizedBox(height: 18),
          ],

          // Full Transaction Ledger
          pw.Text(
            'Transaction Ledger (${transactions.length})',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: darkInk,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            border: pw.TableBorder.all(color: borderClr, width: 0.5),
            headerDecoration: const pw.BoxDecoration(color: darkInk),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 8.5,
              color: PdfColors.white,
            ),
            oddRowDecoration: const pw.BoxDecoration(color: altRowClr),
            cellStyle: const pw.TextStyle(fontSize: 8.2, color: darkInk),
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4.5),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerLeft,
              4: pw.Alignment.center,
              5: pw.Alignment.centerRight,
            },
            headers: const [
              'Date',
              'Particulars',
              'Category',
              'Bank',
              'Type',
              'Amount',
            ],
            data: transactions.map((tx) {
              final sign = tx.isDeposit ? '+' : '-';
              final bankOrCard = (tx.creditCardName != null &&
                      tx.creditCardName!.isNotEmpty)
                  ? '${bankNameResolver(tx.bankId)} (${tx.creditCardName})'
                  : bankNameResolver(tx.bankId);
              return [
                _dateFmt.format(tx.timestamp),
                tx.title.isNotEmpty ? tx.title : '-',
                tx.categoryName,
                bankOrCard,
                tx.transactionType,
                '$sign${_inrPdf.format(tx.amount)}',
              ];
            }).toList(),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  pw.Widget _kpiBox(
    String label,
    String value,
    String sub,
    PdfColor valueColor,
    PdfColor borderColor,
  ) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: borderColor, width: 0.8),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: const pw.TextStyle(
                fontSize: 8,
                color: PdfColor.fromInt(0xFF6B7280),
              ),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 10.5,
                fontWeight: pw.FontWeight.bold,
                color: valueColor,
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              sub,
              style: const pw.TextStyle(
                fontSize: 7.5,
                color: PdfColor.fromInt(0xFF6B7280),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Uint8List generateExcelReportBytes({
    required List<ExpenseItem> transactions,
    required ReportSummary summary,
    required String periodLabel,
    required String bankLabel,
    required String userEmail,
    required String Function(String bankId) bankNameResolver,
    List<CreditCardReportRow> creditCardRows = const [],
    List<EmiReportRow> emiRows = const [],
    String? cardFilterLabel,
  }) {
    final excel = Excel.createExcel();

    // Sheet 1: Summary
    final summarySheet = excel['Summary'];
    excel.setDefaultSheet('Summary');

    summarySheet.appendRow([TextCellValue('MacTrack Financial Report')]);
    summarySheet.appendRow([TextCellValue('Period'), TextCellValue(periodLabel)]);
    summarySheet.appendRow([TextCellValue('Account'), TextCellValue(bankLabel)]);
    if (cardFilterLabel != null && cardFilterLabel.isNotEmpty) {
      summarySheet.appendRow(
          [TextCellValue('Credit Card Filter'), TextCellValue(cardFilterLabel)]);
    }
    if (userEmail.isNotEmpty) {
      summarySheet.appendRow([TextCellValue('User'), TextCellValue(userEmail)]);
    }
    summarySheet.appendRow([
      TextCellValue('Generated On'),
      TextCellValue(DateFormat('dd MMM yyyy HH:mm').format(DateTime.now())),
    ]);
    summarySheet.appendRow([TextCellValue('')]);

    summarySheet.appendRow([
      TextCellValue('Metric'),
      TextCellValue('Value (INR)'),
    ]);
    summarySheet.appendRow([
      TextCellValue('Total Inflow (Deposits)'),
      DoubleCellValue(summary.totalInflow),
    ]);
    summarySheet.appendRow([
      TextCellValue('Total Outflow (Withdrawals + Transfers)'),
      DoubleCellValue(summary.totalOutflow),
    ]);
    summarySheet.appendRow([
      TextCellValue('Credit Card Spend (Period)'),
      DoubleCellValue(summary.totalCreditSpend),
    ]);
    summarySheet.appendRow([
      TextCellValue('Credit Card Repayments (Period)'),
      DoubleCellValue(summary.totalCardRepayments),
    ]);
    summarySheet.appendRow([
      TextCellValue('EMI Installment Spend (Period)'),
      DoubleCellValue(summary.totalEmiSpend),
    ]);
    summarySheet.appendRow([
      TextCellValue('Total Credit Card Outstanding'),
      DoubleCellValue(
        creditCardRows.fold<double>(0, (s, c) => s + c.outstanding),
      ),
    ]);
    summarySheet.appendRow([
      TextCellValue('Total Remaining EMI Balance'),
      DoubleCellValue(
        emiRows.fold<double>(0, (s, e) => s + e.remainingAmount),
      ),
    ]);
    summarySheet.appendRow([
      TextCellValue('Net Cashflow'),
      DoubleCellValue(summary.netCashflow),
    ]);
    summarySheet.appendRow([
      TextCellValue('Salary Income'),
      DoubleCellValue(summary.salaryIncome),
    ]);
    summarySheet.appendRow([
      TextCellValue('Savings Rate (%)'),
      DoubleCellValue(double.parse(summary.savingsRatePercent.toStringAsFixed(2))),
    ]);
    summarySheet.appendRow([
      TextCellValue('Transaction Count'),
      IntCellValue(summary.transactionCount),
    ]);
    summarySheet.appendRow([TextCellValue('')]);

    summarySheet.appendRow([
      TextCellValue('Category'),
      TextCellValue('Transactions'),
      TextCellValue('Amount (INR)'),
      TextCellValue('Share (%)'),
    ]);
    for (final cat in summary.categoryBreakdown) {
      summarySheet.appendRow([
        TextCellValue(cat.categoryName),
        IntCellValue(cat.count),
        DoubleCellValue(cat.amount),
        DoubleCellValue(double.parse(cat.percentage.toStringAsFixed(2))),
      ]);
    }

    // Sheet 2: Transactions
    final txSheet = excel['Transactions'];
    txSheet.appendRow([
      TextCellValue('Date'),
      TextCellValue('Time'),
      TextCellValue('Description'),
      TextCellValue('Category'),
      TextCellValue('Bank'),
      TextCellValue('Credit Card'),
      TextCellValue('Type'),
      TextCellValue('Amount (INR)'),
      TextCellValue('Contact'),
      TextCellValue('Reference'),
      TextCellValue('Note'),
      TextCellValue('Source'),
    ]);

    for (final tx in transactions) {
      txSheet.appendRow([
        TextCellValue(DateFormat('yyyy-MM-dd').format(tx.timestamp)),
        TextCellValue(DateFormat('HH:mm').format(tx.timestamp)),
        TextCellValue(tx.title),
        TextCellValue(tx.categoryName),
        TextCellValue(bankNameResolver(tx.bankId)),
        TextCellValue(tx.creditCardName ?? ''),
        TextCellValue(tx.transactionType),
        DoubleCellValue(tx.amount),
        TextCellValue(tx.counterpartyName ?? ''),
        TextCellValue(tx.reference ?? ''),
        TextCellValue(tx.note ?? ''),
        TextCellValue(tx.source ?? 'manual'),
      ]);
    }

    // Sheet 3: Monthly Trend
    final monthSheet = excel['Monthly Trend'];
    monthSheet.appendRow([
      TextCellValue('Month'),
      TextCellValue('Transactions'),
      TextCellValue('Inflow (INR)'),
      TextCellValue('Outflow (INR)'),
      TextCellValue('Net Cashflow (INR)'),
    ]);
    for (final m in summary.monthlyBreakdown) {
      monthSheet.appendRow([
        TextCellValue(m.label),
        IntCellValue(m.count),
        DoubleCellValue(m.inflow),
        DoubleCellValue(m.outflow),
        DoubleCellValue(m.net),
      ]);
    }

    // Sheet 4: Credit Cards
    if (creditCardRows.isNotEmpty) {
      final cardSheet = excel['Credit Cards'];
      cardSheet.appendRow([
        TextCellValue('Card Name'),
        TextCellValue('Issuer'),
        TextCellValue('Monthly Limit (INR)'),
        TextCellValue('Period Spend (INR)'),
        TextCellValue('Outstanding Due (INR)'),
        TextCellValue('Due Day'),
        TextCellValue('Auto-Pay'),
      ]);
      for (final c in creditCardRows) {
        cardSheet.appendRow([
          TextCellValue(c.cardName),
          TextCellValue(c.issuerName),
          DoubleCellValue(c.monthlyLimit),
          DoubleCellValue(c.periodSpend),
          DoubleCellValue(c.outstanding),
          IntCellValue(c.dueDay),
          TextCellValue(c.autoPayEnabled ? 'Enabled' : 'Manual'),
        ]);
      }
    }

    // Sheet 5: EMI Plans
    if (emiRows.isNotEmpty) {
      final emiSheet = excel['EMI Plans'];
      emiSheet.appendRow([
        TextCellValue('EMI Title'),
        TextCellValue('Account / Card'),
        TextCellValue('Monthly EMI (INR)'),
        TextCellValue('Total Amount (INR)'),
        TextCellValue('Paid Installments'),
        TextCellValue('Tenure (Months)'),
        TextCellValue('Remaining Amount (INR)'),
        TextCellValue('Status'),
      ]);
      for (final e in emiRows) {
        emiSheet.appendRow([
          TextCellValue(e.title),
          TextCellValue(e.accountLabel),
          DoubleCellValue(e.monthlyAmount),
          DoubleCellValue(e.totalAmount),
          IntCellValue(e.paidInstallments),
          IntCellValue(e.tenureMonths),
          DoubleCellValue(e.remainingAmount),
          TextCellValue(
            e.paidInstallments >= e.tenureMonths
                ? 'Completed'
                : (e.isActive ? 'Active' : 'Paused'),
          ),
        ]);
      }
    }

    // Remove unused default Sheet1 if present
    if (excel.tables.containsKey('Sheet1')) {
      excel.delete('Sheet1');
    }

    final encoded = excel.encode();
    if (encoded == null) {
      throw StateError('Failed to encode Excel workbook.');
    }
    return Uint8List.fromList(encoded);
  }

  /// Saves and shares (mobile) or lets user save (desktop) a generated report file.
  Future<String> saveOrShareReport({
    required Uint8List bytes,
    required String baseFileName,
    required String extension,
    required String mimeType,
    required String subject,
  }) async {
    final fileName = '${baseFileName}_${_fileStamp.format(DateTime.now())}.$extension';

    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Report',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: [extension],
      );
      if (savedPath != null && savedPath.isNotEmpty) {
        final outFile = File(savedPath);
        await outFile.writeAsBytes(bytes, flush: true);
        return savedPath;
      }
      final docsDir = await getApplicationDocumentsDirectory();
      final fallback = File('${docsDir.path}${Platform.pathSeparator}$fileName');
      await fallback.writeAsBytes(bytes, flush: true);
      return fallback.path;
    }

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType, name: fileName)],
        subject: subject,
      ),
    );
    return file.path;
  }
}

