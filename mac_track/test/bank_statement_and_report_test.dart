import 'dart:convert';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/expense_item.dart';
import 'package:mac_track/models/reminder_item.dart';
import 'package:mac_track/services/account_backup_service.dart';
import 'package:mac_track/services/report_export_service.dart';
import 'package:mac_track/utils/bank_statement_parser.dart';
import 'package:mac_track/utils/report_analytics.dart';

void main() {
  final parser = BankStatementParser();

  group('Multi-Bank Statement Parser', () {
    test('parses HDFC CSV with banner metadata and separator rows', () {
      const csv = '''
HDFC BANK LTD
Account No,50100123456789
Statement From,01/11/2026 To 30/11/2026

Date,Narration,Chq./Ref.No.,Value Dt,Withdrawal Amt.,Deposit Amt.,Closing Balance
********,********,********,********,********,********,********
01/11/26,UPI-SWIGGY-12345,4312009911,01/11/26,450.00,,49550.00
05/11/26,NEFT CR-ACME TECH SALARY,N12345678,05/11/26,,85000.00,134550.00
30/11/26,Closing Balance,,,,,134550.00
''';

      final result = parser.parseBytesDetailed(
        utf8.encode(csv),
        extension: 'csv',
      );

      expect(result.detectedFormatLabel, 'HDFC Bank');
      expect(result.transactions.length, 2);
      expect(result.transactions[0].debit, 450.0);
      expect(result.transactions[0].credit, 0.0);
      expect(result.transactions[0].reference, '4312009911');
      expect(result.transactions[1].credit, 85000.0);
      expect(result.transactions[1].isCredit, isTrue);
    });

    test('parses ICICI Excel (.xlsx) with metadata header rows', () {
      final excel = Excel.createExcel();
      final sheet = excel['Sheet1'];

      sheet.appendRow([TextCellValue('ICICI Bank Statement')]);
      sheet.appendRow([TextCellValue('Account Number'), TextCellValue('000401555123')]);
      sheet.appendRow([TextCellValue('')]);
      sheet.appendRow([
        TextCellValue('S No.'),
        TextCellValue('Value Date'),
        TextCellValue('Transaction Date'),
        TextCellValue('Cheque Number'),
        TextCellValue('Transaction Remarks'),
        TextCellValue('Withdrawal Amount (INR )'),
        TextCellValue('Deposit Amount (INR )'),
        TextCellValue('Balance (INR )'),
      ]);
      sheet.appendRow([
        const IntCellValue(1),
        TextCellValue('10/11/2026'),
        TextCellValue('10/11/2026'),
        TextCellValue(''),
        TextCellValue('UPI/ZOMATO/ORDER'),
        const DoubleCellValue(325.50),
        TextCellValue(''),
        const DoubleCellValue(21000.00),
      ]);
      sheet.appendRow([
        const IntCellValue(2),
        TextCellValue('12/11/2026'),
        TextCellValue('12/11/2026'),
        TextCellValue(''),
        TextCellValue('IMPS/REFUND/AMAZON'),
        TextCellValue(''),
        const DoubleCellValue(1299.00),
        const DoubleCellValue(22299.00),
      ]);

      final bytes = excel.encode()!;
      final result = parser.parseBytesDetailed(bytes, extension: 'xlsx');

      expect(result.detectedFormatLabel, 'ICICI Bank');
      expect(result.transactions.length, 2);
      expect(result.transactions[0].debit, 325.50);
      expect(result.transactions[1].credit, 1299.00);
    });

    test('parses Kotak CSV with single Amount and Dr/Cr column', () {
      const csv = '''
Kotak Mahindra Bank
Sl. No.,Transaction Date,Value Date,Description,Chq / Ref No.,Amount,Dr / Cr,Balance
1,14-11-2026,14-11-2026,UPI/UBER INDIA,UTR88712,240.00,DR,18760.00
2,15-11-2026,15-11-2026,INTEREST CREDIT,INT001,150.00,CR,18910.00
''';

      final result = parser.parseBytesDetailed(
        utf8.encode(csv),
        extension: 'csv',
      );

      expect(result.detectedFormatLabel, 'Kotak Mahindra');
      expect(result.transactions.length, 2);
      expect(result.transactions[0].debit, 240.0);
      expect(result.transactions[1].credit, 150.0);
    });

    test('parses SBI tab-delimited .xls export', () {
      const tsv =
          'State Bank of India\n'
          'Txn Date\tValue Date\tDescription\tRef No./Cheque No.\tDebit\tCredit\tBalance\n'
          '18 Nov 2026\t18 Nov 2026\tATM CASH WITHDRAWAL\t99123\t2,000.00\t\t15,000.00\n'
          '20 Nov 2026\t20 Nov 2026\tBY TRANSFER NEFT\t44556\t\t5,000.00\t20,000.00\n';

      final result = parser.parseBytesDetailed(
        utf8.encode(tsv),
        extension: 'xls',
      );

      expect(result.detectedFormatLabel, 'SBI');
      expect(result.transactions.length, 2);
      expect(result.transactions[0].debit, 2000.0);
      expect(result.transactions[1].credit, 5000.0);
    });

    test('parses Federal & Canara HTML table .xls export', () {
      const html = '''
<html><body>
<table>
  <tr><td colspan="6">Federal Bank Statement</td></tr>
  <tr><th>Tran Date</th><th>Value Date</th><th>Particulars</th><th>Debit</th><th>Credit</th><th>Balance</th></tr>
  <tr><td>21/11/2026</td><td>21/11/2026</td><td>KSEB ELECTRICITY BILL</td><td>1,420.00</td><td></td><td>41,000.00</td></tr>
  <tr><td>22/11/2026</td><td>22/11/2026</td><td>UPI RECEIVED</td><td></td><td>600.00</td><td>41,600.00</td></tr>
</table>
</body></html>
''';

      final result = parser.parseBytesDetailed(
        utf8.encode(html),
        extension: 'xls',
      );

      expect(result.detectedFormatLabel, 'Federal Bank');
      expect(result.transactions.length, 2);
      expect(result.transactions[0].debit, 1420.0);
      expect(result.transactions[1].credit, 600.0);
    });
  });

  group('Reports Analytics & PDF/Excel Export', () {
    final sampleTxns = [
      ExpenseItem(
        id: '1',
        amount: 50000,
        bankId: 'hdfc',
        title: 'Monthly Salary',
        categoryId: 'salary',
        categoryName: 'Salary',
        transactionType: AppConstants.transactionTypeDeposit,
        timestamp: DateTime(2026, 11, 1),
        raw: const {},
      ),
      ExpenseItem(
        id: '2',
        amount: 12000,
        bankId: 'hdfc',
        title: 'House Rent',
        categoryId: 'rent',
        categoryName: 'Rent',
        transactionType: AppConstants.transactionTypeWithdraw,
        timestamp: DateTime(2026, 11, 3),
        raw: const {},
      ),
      ExpenseItem(
        id: '3',
        amount: 3000,
        bankId: 'icici',
        title: 'Swiggy Orders',
        categoryId: 'food',
        categoryName: 'Food',
        transactionType: AppConstants.transactionTypeWithdraw,
        timestamp: DateTime(2026, 11, 10),
        raw: const {},
      ),
    ];

    test('computes report summary accurately and exports PDF & Excel bytes',
        () async {
      final summary = ReportSummary.compute(
        sampleTxns,
        bankNameResolver: (id) => id.toUpperCase(),
      );

      expect(summary.totalInflow, 50000);
      expect(summary.totalOutflow, 15000);
      expect(summary.netCashflow, 35000);
      expect(summary.savingsRatePercent, 70.0);
      expect(summary.categoryBreakdown.length, 2);
      expect(summary.categoryBreakdown.first.categoryName, 'Rent');

      final exportService = ReportExportService();

      final pdfBytes = await exportService.generatePdfReportBytes(
        transactions: sampleTxns,
        summary: summary,
        periodLabel: '01 Nov 2026 - 30 Nov 2026',
        bankLabel: 'All Banks',
        userEmail: 'test@example.com',
        bankNameResolver: (id) => id.toUpperCase(),
      );
      expect(pdfBytes.length, greaterThan(500));
      // PDF magic bytes %PDF
      expect(utf8.decode(pdfBytes.sublist(0, 4)), '%PDF');

      final excelBytes = exportService.generateExcelReportBytes(
        transactions: sampleTxns,
        summary: summary,
        periodLabel: '01 Nov 2026 - 30 Nov 2026',
        bankLabel: 'All Banks',
        userEmail: 'test@example.com',
        bankNameResolver: (id) => id.toUpperCase(),
      );
      expect(excelBytes.length, greaterThan(500));
      // ZIP/XLSX magic bytes PK
      expect(excelBytes[0], 0x50);
      expect(excelBytes[1], 0x4B);
    });

    test('includes credit cards and EMIs in report summary and exports',
        () async {
      final txns = [
        ...sampleTxns,
        ExpenseItem(
          id: '4',
          amount: 4500,
          bankId: 'hdfc',
          title: 'Amazon Shopping',
          categoryId: 'shopping',
          categoryName: 'Shopping',
          transactionType: AppConstants.transactionTypeCreditExpense,
          timestamp: DateTime(2026, 11, 15),
          creditCardId: 'cc_1',
          creditCardName: 'HDFC Millennia',
          raw: const {},
        ),
        ExpenseItem(
          id: '5',
          amount: 2500,
          bankId: 'hdfc',
          title: 'Laptop (EMI 2/6)',
          categoryId: 'shopping',
          categoryName: 'Shopping',
          transactionType: AppConstants.transactionTypeWithdraw,
          timestamp: DateTime(2026, 11, 18),
          emiPlanId: 'emi_1',
          source: 'emi_auto',
          raw: const {},
        ),
      ];

      final summary = ReportSummary.compute(
        txns,
        bankNameResolver: (id) => id.toUpperCase(),
      );

      expect(summary.totalCreditSpend, 4500);
      expect(summary.creditSpendCount, 1);
      expect(summary.totalEmiSpend, 2500);
      expect(summary.emiTxnCount, 1);

      const cards = [
        CreditCardReportRow(
          cardId: 'cc_1',
          cardName: 'HDFC Millennia',
          issuerName: 'HDFC Bank',
          monthlyLimit: 100000,
          periodSpend: 4500,
          outstanding: 4500,
          dueDay: 5,
          autoPayEnabled: true,
        ),
      ];
      const emis = [
        EmiReportRow(
          emiId: 'emi_1',
          title: 'Laptop',
          accountLabel: 'HDFC',
          monthlyAmount: 2500,
          totalAmount: 15000,
          paidInstallments: 2,
          tenureMonths: 6,
          remainingAmount: 10000,
          isActive: true,
          isCreditCardEmi: false,
        ),
      ];

      final exportService = ReportExportService();
      final pdfBytes = await exportService.generatePdfReportBytes(
        transactions: txns,
        summary: summary,
        periodLabel: '01 Nov 2026 - 30 Nov 2026',
        bankLabel: 'All Banks',
        userEmail: 'test@example.com',
        bankNameResolver: (id) => id.toUpperCase(),
        creditCardRows: cards,
        emiRows: emis,
      );
      expect(utf8.decode(pdfBytes.sublist(0, 4)), '%PDF');

      final excelBytes = exportService.generateExcelReportBytes(
        transactions: txns,
        summary: summary,
        periodLabel: '01 Nov 2026 - 30 Nov 2026',
        bankLabel: 'All Banks',
        userEmail: 'test@example.com',
        bankNameResolver: (id) => id.toUpperCase(),
        creditCardRows: cards,
        emiRows: emis,
      );
      final decodedExcel = Excel.decodeBytes(excelBytes);
      expect(decodedExcel.tables.containsKey('Credit Cards'), isTrue);
      expect(decodedExcel.tables.containsKey('EMI Plans'), isTrue);
    });
  });

  group('AccountBackupService reminder round-trip', () {
    test('preserves active reminder fields across JSON encode and decode', () {
      final start = DateTime(2027, 1, 10, 9, 30);
      final reminder = ReminderItem(
        id: 'rem_test_1',
        title: 'Credit Card Bill',
        frequency: AppConstants.reminderMonthly,
        hour: 9,
        minute: 30,
        startDate: start,
        isActive: true,
        createdAt: start,
        updatedAt: start,
      );

      final jsonStr = AccountBackupService.encodeBackupJson(
        sourceEmail: 'a@example.com',
        collections: {
          FirebaseConstants.remindersCollection: {
            reminder.id: reminder.toMap(),
          },
        },
      );

      final payload = AccountBackupService.decodeBackupJson(jsonStr);
      final restoredMap = payload
          .collections[FirebaseConstants.remindersCollection]?['rem_test_1'];
      expect(restoredMap, isNotNull);

      final restored = ReminderItem.fromMap('rem_test_1', restoredMap!);
      expect(restored.title, 'Credit Card Bill');
      expect(restored.frequency, AppConstants.reminderMonthly);
      expect(restored.hour, 9);
      expect(restored.minute, 30);
      expect(restored.isActive, isTrue);
    });
  });
}
