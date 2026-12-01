import 'dart:convert';
import 'dart:io';
import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'transaction_field_dictionary.dart';

enum BankStatementFormat {
  autoDetect('Auto Detect'),
  hdfc('HDFC Bank'),
  icici('ICICI Bank'),
  sbi('SBI'),
  kotak('Kotak Mahindra'),
  federal('Federal Bank'),
  canara('Canara Bank'),
  axis('Axis Bank'),
  pnb('PNB'),
  bob('Bank of Baroda'),
  idfc('IDFC First'),
  indusind('IndusInd Bank'),
  yes('Yes Bank'),
  other('Other Bank');

  final String label;
  const BankStatementFormat(this.label);

  static BankStatementFormat fromBankId(String? bankId) {
    final key = (bankId ?? '').toLowerCase();
    if (key.contains('hdfc')) return BankStatementFormat.hdfc;
    if (key.contains('icici')) return BankStatementFormat.icici;
    if (key.contains('sbi')) return BankStatementFormat.sbi;
    if (key.contains('kotak')) return BankStatementFormat.kotak;
    if (key.contains('federal')) return BankStatementFormat.federal;
    if (key.contains('canara')) return BankStatementFormat.canara;
    if (key.contains('axis')) return BankStatementFormat.axis;
    if (key.contains('pnb')) return BankStatementFormat.pnb;
    if (key.contains('bob') || key.contains('baroda')) {
      return BankStatementFormat.bob;
    }
    if (key.contains('idfc')) return BankStatementFormat.idfc;
    if (key.contains('indus')) return BankStatementFormat.indusind;
    if (key.contains('yes')) return BankStatementFormat.yes;
    return BankStatementFormat.autoDetect;
  }
}

class BankTransaction {
  final DateTime date;
  final String description;
  final double debit;
  final double credit;
  final double balance;
  final String reference;

  const BankTransaction({
    required this.date,
    required this.description,
    required this.debit,
    required this.credit,
    required this.balance,
    required this.reference,
  });

  bool get isCredit => credit > 0 && debit == 0;
  double get amount => debit > 0 ? debit : credit;
}

class BankStatementParseResult {
  final List<BankTransaction> transactions;
  final String detectedFormatLabel;
  final int skippedSummaryRows;

  const BankStatementParseResult({
    required this.transactions,
    required this.detectedFormatLabel,
    this.skippedSummaryRows = 0,
  });
}

class BankStatementParser {
  Future<List<BankTransaction>> parseFile(
    File file, {
    BankStatementFormat bankHint = BankStatementFormat.autoDetect,
  }) async {
    final result = await parseFileDetailed(file, bankHint: bankHint);
    return result.transactions;
  }

  Future<BankStatementParseResult> parseFileDetailed(
    File file, {
    BankStatementFormat bankHint = BankStatementFormat.autoDetect,
  }) async {
    final extension = file.path.split('.').last.toLowerCase();
    final bytes = await file.readAsBytes();
    return parseBytesDetailed(
      bytes,
      extension: extension,
      bankHint: bankHint,
    );
  }

  BankStatementParseResult parseBytesDetailed(
    List<int> bytes, {
    required String extension,
    BankStatementFormat bankHint = BankStatementFormat.autoDetect,
  }) {
    if (bytes.isEmpty) {
      throw const FormatException('The selected statement file is empty.');
    }

    final ext = extension.toLowerCase();

    // Check Zip magic bytes (PK..) -> genuine XLSX even if named .xls
    final isZip = bytes.length >= 2 && bytes[0] == 0x50 && bytes[1] == 0x4B;
    // Check OLE2 binary .xls magic bytes (D0 CF 11 E0)
    final isLegacyBinaryXls = bytes.length >= 4 &&
        bytes[0] == 0xD0 &&
        bytes[1] == 0xCF &&
        bytes[2] == 0x11 &&
        bytes[3] == 0xE0;

    if (ext == 'xlsx' || isZip) {
      return _parseXlsxBytes(bytes, bankHint: bankHint);
    }

    if (isLegacyBinaryXls) {
      throw UnsupportedError(
        'Legacy binary Excel 97-2003 (.xls) is not supported directly. '
        'Please open it and Save As .xlsx or .csv.',
      );
    }

    // Decode text (UTF-8 / Latin-1 fallback for Indian bank CSV/TSV/HTML-xls exports)
    final text = _decodeText(bytes);
    final trimmedLower = text.trimLeft().toLowerCase();

    if (trimmedLower.startsWith('<html') ||
        trimmedLower.startsWith('<!doctype') ||
        trimmedLower.contains('<table')) {
      final rows = _parseHtmlTableRows(text);
      return _processRows(rows, bankHint: bankHint);
    }

    if (trimmedLower.startsWith('<?xml') && text.contains('<Row')) {
      final rows = _parseSpreadsheetXmlRows(text);
      return _processRows(rows, bankHint: bankHint);
    }

    if (ext == 'csv' || ext == 'txt' || ext == 'tsv' || ext == 'xls') {
      final rows = _parseDelimitedText(text);
      return _processRows(rows, bankHint: bankHint);
    }

    throw UnsupportedError('Unsupported file format: .$ext');
  }

  String _decodeText(List<int> bytes) {
    // Strip UTF-8 BOM if present
    var data = bytes;
    if (data.length >= 3 &&
        data[0] == 0xEF &&
        data[1] == 0xBB &&
        data[2] == 0xBF) {
      data = data.sublist(3);
    }
    try {
      return utf8.decode(data);
    } catch (_) {
      return latin1.decode(data);
    }
  }

  List<List<dynamic>> _parseDelimitedText(String content) {
    final lines = const LineSplitter().convert(content);
    // Auto-detect delimiter across first 25 non-empty lines (comma, tab, semicolon, pipe)
    String delimiter = ',';
    int bestTabs = 0;
    int bestCommas = 0;
    int bestSemicolons = 0;
    int bestPipes = 0;

    for (final line in lines.take(30)) {
      if (line.trim().isEmpty) continue;
      bestTabs += '\t'.allMatches(line).length;
      bestCommas += ','.allMatches(line).length;
      bestSemicolons += ';'.allMatches(line).length;
      bestPipes += '|'.allMatches(line).length;
    }

    if (bestTabs > bestCommas && bestTabs >= bestSemicolons) {
      delimiter = '\t';
    } else if (bestSemicolons > bestCommas && bestSemicolons > bestTabs) {
      delimiter = ';';
    } else if (bestPipes > bestCommas && bestPipes > bestTabs) {
      delimiter = '|';
    }

    try {
      final decoder = CsvCodec(fieldDelimiter: delimiter).decoder;
      return decoder.convert(content);
    } catch (_) {
      return lines.map((l) => l.split(delimiter)).toList();
    }
  }

  BankStatementParseResult _parseXlsxBytes(
    List<int> bytes, {
    required BankStatementFormat bankHint,
  }) {
    final excel = Excel.decodeBytes(bytes);
    if (excel.tables.isEmpty) {
      return const BankStatementParseResult(
        transactions: [],
        detectedFormatLabel: 'Empty Workbook',
      );
    }

    BankStatementParseResult? bestResult;

    for (final sheet in excel.tables.values) {
      final rows = sheet.rows
          .map((row) => row.map((cell) => _extractExcelCell(cell)).toList())
          .toList();

      if (rows.isEmpty) continue;

      try {
        final result = _processRows(rows, bankHint: bankHint);
        if (bestResult == null ||
            result.transactions.length > bestResult.transactions.length) {
          bestResult = result;
        }
      } catch (_) {
        // Try next sheet
      }
    }

    if (bestResult == null) {
      throw const FormatException(
        'Could not locate a transaction table in the Excel workbook.',
      );
    }
    return bestResult;
  }

  dynamic _extractExcelCell(Data? cell) {
    if (cell == null || cell.value == null) return '';
    final val = cell.value;

    if (val is TextCellValue) return val.value.text ?? val.value.toString();
    if (val is IntCellValue) return val.value;
    if (val is DoubleCellValue) return val.value;
    if (val is BoolCellValue) return val.value;
    if (val is DateCellValue) {
      return DateTime(val.year, val.month, val.day);
    }
    if (val is DateTimeCellValue) {
      return DateTime(
        val.year,
        val.month,
        val.day,
        val.hour,
        val.minute,
        val.second,
      );
    }
    if (val is FormulaCellValue) {
      return val.formula;
    }
    return val.toString();
  }

  List<List<dynamic>> _parseHtmlTableRows(String html) {
    final rows = <List<dynamic>>[];
    final trRegex = RegExp(r'<tr[^>]*>(.*?)</tr>',
        caseSensitive: false, dotAll: true);
    final tdRegex = RegExp(r'<t[dh][^>]*>(.*?)</t[dh]>',
        caseSensitive: false, dotAll: true);
    final tagRegex = RegExp(r'<[^>]+>');

    for (final trMatch in trRegex.allMatches(html)) {
      final rowHtml = trMatch.group(1) ?? '';
      final cells = <String>[];
      for (final tdMatch in tdRegex.allMatches(rowHtml)) {
        final rawCell = (tdMatch.group(1) ?? '')
            .replaceAll(tagRegex, ' ')
            .replaceAll('&nbsp;', ' ')
            .replaceAll('&amp;', '&')
            .replaceAll('&lt;', '<')
            .replaceAll('&gt;', '>')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        cells.add(rawCell);
      }
      if (cells.isNotEmpty) {
        rows.add(cells);
      }
    }
    return rows;
  }

  List<List<dynamic>> _parseSpreadsheetXmlRows(String xml) {
    final rows = <List<dynamic>>[];
    final rowRegex = RegExp(r'<Row[^>]*>(.*?)</Row>',
        caseSensitive: false, dotAll: true);
    final cellRegex = RegExp(r'<Cell[^>]*>(.*?)</Cell>',
        caseSensitive: false, dotAll: true);
    final tagRegex = RegExp(r'<[^>]+>');

    for (final rowMatch in rowRegex.allMatches(xml)) {
      final rowContent = rowMatch.group(1) ?? '';
      final cells = <String>[];
      for (final cellMatch in cellRegex.allMatches(rowContent)) {
        final val = (cellMatch.group(1) ?? '')
            .replaceAll(tagRegex, ' ')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        cells.add(val);
      }
      if (cells.isNotEmpty) {
        rows.add(cells);
      }
    }
    return rows;
  }

  BankStatementParseResult _processRows(
    List<List<dynamic>> rows, {
    BankStatementFormat bankHint = BankStatementFormat.autoDetect,
  }) {
    if (rows.isEmpty) {
      return const BankStatementParseResult(
        transactions: [],
        detectedFormatLabel: 'Empty',
      );
    }

    // 1. Sniff bank name from statement banner metadata rows (before header)
    final detectedBannerBank = _detectBankFromBanner(rows);
    final effectiveFormat = bankHint != BankStatementFormat.autoDetect
        ? bankHint
        : detectedBannerBank;

    // 2. Scan up to 80 rows to locate the true transaction table header row
    int? headerRowIndex;
    Map<String, int> fieldIndexMap = {};
    int bestHeaderScore = -1;

    final maxScan = rows.length < 80 ? rows.length : 80;
    for (int r = 0; r < maxScan; r++) {
      final row = rows[r];
      if (row.length < 3) continue;

      final tempMap = <String, int>{};
      for (int c = 0; c < row.length; c++) {
        final header = row[c]?.toString().trim() ?? '';
        if (header.isEmpty) continue;

        final detected = TransactionFieldDictionary.detectField(header);
        if (detected == null) continue;

        // Prefer primary "Transaction Date" over "Value Date" if both appear
        if (detected == 'date' && tempMap.containsKey('date')) {
          final lower = header.toLowerCase();
          if (lower.contains('txn') ||
              lower.contains('tran') ||
              lower == 'date') {
            tempMap['date'] = c;
          }
          continue;
        }

        tempMap.putIfAbsent(detected, () => c);
      }

      final hasDesc = tempMap.containsKey('description');
      final hasMoney = tempMap.containsKey('debit') ||
          tempMap.containsKey('credit') ||
          tempMap.containsKey('amount');

      if (hasDesc && hasMoney) {
        int score = tempMap.length * 10;
        if (tempMap.containsKey('date')) score += 20;
        if (tempMap.containsKey('debit') && tempMap.containsKey('credit')) {
          score += 15;
        }
        if (tempMap.containsKey('balance')) score += 5;

        if (score > bestHeaderScore) {
          bestHeaderScore = score;
          headerRowIndex = r;
          fieldIndexMap = tempMap;
        }
      }
    }

    if (headerRowIndex == null) {
      throw const FormatException(
        'Unable to detect statement columns (Date, Description/Narration, Debit/Credit or Amount).',
      );
    }

    final hasDebit = fieldIndexMap.containsKey('debit');
    final hasCredit = fieldIndexMap.containsKey('credit');
    final hasDebitCredit = hasDebit && hasCredit;
    final hasAmount = fieldIndexMap.containsKey('amount');
    final hasType = fieldIndexMap.containsKey('type');
    final hasDate = fieldIndexMap.containsKey('date');
    final hasBalance = fieldIndexMap.containsKey('balance');
    final hasReference = fieldIndexMap.containsKey('reference');

    final transactions = <BankTransaction>[];
    int skippedSummaryRows = 0;
    DateTime? lastValidDate;

    for (int r = headerRowIndex + 1; r < rows.length; r++) {
      final row = rows[r];
      if (row.isEmpty) continue;

      try {
        final descIdx = fieldIndexMap['description']!;
        final rawDesc = descIdx < row.length
            ? (row[descIdx]?.toString().trim() ?? '')
            : '';

        if (_isSeparatorOrSummaryRow(row, rawDesc)) {
          skippedSummaryRows++;
          continue;
        }
        if (rawDesc.isEmpty) continue;

        double debit = 0;
        double credit = 0;
        double balance = 0;
        String reference = '';

        if (hasReference) {
          final refIdx = fieldIndexMap['reference']!;
          if (refIdx < row.length) {
            reference = row[refIdx]?.toString().trim() ?? '';
          }
        }

        if (hasBalance) {
          final balIdx = fieldIndexMap['balance']!;
          if (balIdx < row.length) {
            balance = _parseAmount(row[balIdx]).abs();
          }
        }

        // Amount parsing
        if (hasDebitCredit) {
          final dIdx = fieldIndexMap['debit']!;
          final cIdx = fieldIndexMap['credit']!;
          final dVal = dIdx < row.length ? _parseAmount(row[dIdx]).abs() : 0.0;
          final cVal = cIdx < row.length ? _parseAmount(row[cIdx]).abs() : 0.0;

          if (dVal > 0 && cVal == 0) {
            debit = dVal;
          } else if (cVal > 0 && dVal == 0) {
            credit = cVal;
          } else if (dVal > 0 && cVal > 0) {
            // Rare malformed row: treat non-zero higher or debit
            debit = dVal;
          }
        } else if (hasAmount) {
          final amtIdx = fieldIndexMap['amount']!;
          final rawCell = amtIdx < row.length ? row[amtIdx] : null;
          final rawText = rawCell?.toString().trim() ?? '';
          final parsed = _parseAmount(rawCell);

          if (hasType) {
            final tIdx = fieldIndexMap['type']!;
            final typeText = tIdx < row.length
                ? (row[tIdx]?.toString().toLowerCase().trim() ?? '')
                : '';
            if (_looksLikeCredit(typeText) || _looksLikeCredit(rawText)) {
              credit = parsed.abs();
            } else {
              debit = parsed.abs();
            }
          } else if (_looksLikeCredit(rawText)) {
            credit = parsed.abs();
          } else if (_looksLikeDebit(rawText) || parsed < 0) {
            debit = parsed.abs();
          } else {
            // Default unsigned single-amount statement without type column
            debit = parsed.abs();
          }
        } else if (hasDebit) {
          final dIdx = fieldIndexMap['debit']!;
          debit = dIdx < row.length ? _parseAmount(row[dIdx]).abs() : 0.0;
        } else if (hasCredit) {
          final cIdx = fieldIndexMap['credit']!;
          credit = cIdx < row.length ? _parseAmount(row[cIdx]).abs() : 0.0;
        }

        if (debit <= 0 && credit <= 0) continue;

        // Date parsing
        DateTime date = lastValidDate ?? DateTime.now();
        if (hasDate) {
          final dateIdx = fieldIndexMap['date']!;
          if (dateIdx < row.length) {
            final parsedDate = _parseDateDynamic(row[dateIdx]);
            if (parsedDate != null) {
              date = parsedDate;
              lastValidDate = parsedDate;
            } else if (lastValidDate == null) {
              // Header-like or non-transaction footer without date
              continue;
            }
          }
        }

        transactions.add(
          BankTransaction(
            date: date,
            description: rawDesc,
            debit: debit,
            credit: credit,
            balance: balance,
            reference: reference,
          ),
        );
      } catch (_) {
        continue;
      }
    }

    return BankStatementParseResult(
      transactions: transactions,
      detectedFormatLabel: effectiveFormat.label,
      skippedSummaryRows: skippedSummaryRows,
    );
  }

  BankStatementFormat _detectBankFromBanner(List<List<dynamic>> rows) {
    final banner = rows
        .take(20)
        .map((r) => r.map((c) => c?.toString() ?? '').join(' ').toLowerCase())
        .join(' ');

    if (banner.contains('hdfc')) return BankStatementFormat.hdfc;
    if (banner.contains('icici')) return BankStatementFormat.icici;
    if (banner.contains('state bank of india') || banner.contains('sbi')) {
      return BankStatementFormat.sbi;
    }
    if (banner.contains('kotak')) return BankStatementFormat.kotak;
    if (banner.contains('federal bank')) return BankStatementFormat.federal;
    if (banner.contains('canara bank')) return BankStatementFormat.canara;
    if (banner.contains('axis bank')) return BankStatementFormat.axis;
    if (banner.contains('punjab national') || banner.contains('pnb')) {
      return BankStatementFormat.pnb;
    }
    if (banner.contains('bank of baroda')) return BankStatementFormat.bob;
    if (banner.contains('idfc')) return BankStatementFormat.idfc;
    if (banner.contains('indusind')) return BankStatementFormat.indusind;
    if (banner.contains('yes bank')) return BankStatementFormat.yes;
    return BankStatementFormat.autoDetect;
  }

  bool _isSeparatorOrSummaryRow(List<dynamic> row, String desc) {
    final joined =
        row.map((c) => c?.toString().trim() ?? '').join(' ').trim();
    if (joined.isEmpty) return true;

    if (RegExp(r'^[\*\-_=]{3,}$').hasMatch(desc) ||
        RegExp(r'^[\*\-_= ]{5,}$').hasMatch(joined)) {
      return true;
    }

    final lower = desc.toLowerCase();
    const summaryPrefixes = [
      'opening balance',
      'closing balance',
      'brought forward',
      'carried forward',
      'b/f',
      'c/f',
      'statement summary',
      'total',
      'grand total',
      'page ',
      'generated on',
    ];
    for (final prefix in summaryPrefixes) {
      if (lower == prefix || lower.startsWith('$prefix:')) {
        return true;
      }
    }
    return false;
  }

  bool _looksLikeCredit(String val) {
    final v = val.toLowerCase().trim();
    return v == 'cr' ||
        v == 'c' ||
        v.contains('credit') ||
        v.contains('deposit') ||
        v.endsWith(' cr') ||
        v.endsWith('(cr)');
  }

  bool _looksLikeDebit(String val) {
    final v = val.toLowerCase().trim();
    return v == 'dr' ||
        v == 'd' ||
        v.contains('debit') ||
        v.contains('withdraw') ||
        v.endsWith(' dr') ||
        v.endsWith('(dr)');
  }

  double _parseAmount(dynamic raw) {
    if (raw == null) return 0;
    if (raw is num) {
      final d = raw.toDouble();
      return (d.isNaN || d.isInfinite) ? 0 : d;
    }

    var text = raw.toString().trim();
    if (text.isEmpty ||
        text == '-' ||
        text == '--' ||
        text.toLowerCase() == 'na' ||
        text.toLowerCase() == 'n/a' ||
        text.toLowerCase() == 'nil' ||
        text.toLowerCase() == 'null') {
      return 0;
    }

    final isParenNegative = text.startsWith('(') && text.endsWith(')');
    text = text
        .replaceAll(',', '')
        .replaceAll('₹', '')
        .replaceAll('Rs.', '')
        .replaceAll('Rs', '')
        .replaceAll('INR', '')
        .replaceAll(RegExp(r'(cr|dr)', caseSensitive: false), '')
        .replaceAll(RegExp(r'[^\d\.\-]'), '')
        .trim();

    if (text.isEmpty) return 0;
    final val = double.tryParse(text) ?? 0;
    if (val.isNaN || val.isInfinite) return 0;
    return isParenNegative ? -val.abs() : val;
  }

  DateTime? _parseDateDynamic(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw;

    // Excel numeric serial date (e.g. 45321 -> 2024-01-30)
    if (raw is num) {
      final serial = raw.toDouble();
      if (serial > 20000 && serial < 70000) {
        final days = serial.floor();
        final millis = ((serial - days) * 86400000).round();
        return DateTime(1899, 12, 30)
            .add(Duration(days: days, milliseconds: millis));
      }
      return null;
    }

    var value = raw.toString().trim();
    if (value.isEmpty) return null;

    // Normalize multiple spaces or stray trailing timezones
    value = value.replaceAll(RegExp(r'\s+'), ' ');

    // Check if string is an Excel serial number
    final numericSerial = double.tryParse(value);
    if (numericSerial != null && numericSerial > 20000 && numericSerial < 70000) {
      final days = numericSerial.floor();
      return DateTime(1899, 12, 30).add(Duration(days: days));
    }

    const formats = [
      'dd/MM/yyyy',
      'd/M/yyyy',
      'dd/MM/yy',
      'd/M/yy',
      'dd-MM-yyyy',
      'd-M-yyyy',
      'dd-MM-yy',
      'd-M-yy',
      'yyyy-MM-dd',
      'yyyy/MM/dd',
      'dd MMM yyyy',
      'd MMM yyyy',
      'dd-MMM-yyyy',
      'd-MMM-yyyy',
      'dd-MMM-yy',
      'd-MMM-yy',
      'dd MMM yy',
      'dd.MM.yyyy',
      'dd.MM.yy',
      'yyyy.MM.dd',
      'MM/dd/yyyy',
      'MM/dd/yy',
      'MMM dd yyyy',
      'MMM-dd-yyyy',
      'yyyyMMdd',
      'dd/MM/yyyy HH:mm:ss',
      'dd-MM-yyyy HH:mm:ss',
      'yyyy-MM-dd HH:mm:ss',
      'yyyy/MM/dd HH:mm:ss',
      'dd/MM/yy HH:mm:ss',
      'dd-MMM-yyyy HH:mm:ss',
    ];

    for (final format in formats) {
      try {
        return DateFormat(format).parseStrict(value);
      } catch (_) {}
    }

    // Fallback: try first date-like token in string (e.g. "01/12/2024 (IST)")
    final tokenMatch = RegExp(
      r'(\d{1,4}[\/\-\.]\w{1,3}[\/\-\.]\d{2,4})',
    ).firstMatch(value);
    if (tokenMatch != null) {
      final token = tokenMatch.group(1)!;
      for (final format in formats) {
        try {
          return DateFormat(format).parseStrict(token);
        } catch (_) {}
      }
    }

    return DateTime.tryParse(value);
  }
}
