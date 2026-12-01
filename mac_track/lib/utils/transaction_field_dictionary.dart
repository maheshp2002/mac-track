class TransactionFieldDictionary {
  static const Map<String, List<String>> fieldAliases = {
    "type": [
      "dr/cr",
      "cr/dr",
      "dr / cr",
      "cr / dr",
      "debit / credit",
      "debit/credit",
      "credit/debit",
      "transaction type",
      "txn type",
      "type",
      "indicator",
      "d/c",
    ],
    "date": [
      "transaction date",
      "txn date",
      "tran date",
      "date",
      "value date",
      "val date",
      "value dt",
      "posting date",
      "post date",
      "dt",
      "txndate",
      "transaction_dt",
      "trn date",
      "entry date",
      "effective date",
      "process date",
      "txn dt",
      "tran dt",
      "date of txn",
    ],
    "description": [
      "description",
      "narration",
      "transaction remarks",
      "remarks",
      "remark",
      "particulars",
      "details",
      "transaction details",
      "transaction description",
      "txn description",
      "txn details",
      "narr",
      "nar",
      "info",
      "transaction info",
      "ref details",
      "reference details",
      "comment",
      "comments",
      "tran particulars",
      "merchant",
      "payee",
    ],
    "debit": [
      "debit",
      "withdrawal",
      "withdrawals",
      "withdraw",
      "withdrawal amt",
      "withdrawal amount",
      "withdrawal amount inr",
      "withdrawal dr",
      "dr",
      "debit amount",
      "dr amount",
      "debit amt",
      "debit inr",
      "dpst out",
      "outflow",
      "paid out",
    ],
    "credit": [
      "credit",
      "deposit",
      "deposits",
      "deposit amt",
      "deposit amount",
      "deposit amount inr",
      "deposit cr",
      "cr",
      "credit amount",
      "cr amount",
      "credit amt",
      "credit inr",
      "dpst",
      "inflow",
      "received",
    ],
    "amount": [
      "amount",
      "amount inr",
      "txn amount",
      "transaction amount",
      "transaction amount inr",
      "amt",
      "transaction amt",
      "total amount",
      "net amount",
      "inr",
    ],
    "balance": [
      "closing balance",
      "available balance",
      "running balance",
      "balance",
      "balance inr",
      "bal",
      "avail bal",
      "cl bal",
      "ledger balance",
      "account balance",
    ],
    "reference": [
      "chq ref no",
      "chq / ref no",
      "ref no cheque no",
      "reference",
      "ref no",
      "reference no",
      "ref number",
      "utr",
      "utr no",
      "transaction id",
      "txn id",
      "transaction ref",
      "cheque no",
      "chq no",
      "cheque number",
      "ref",
    ],
  };

  static String normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String? detectField(String header) {
    final normalized = normalize(header);
    if (normalized.isEmpty) return null;

    // Explicit guard: combined "debit credit" / "dr cr" indicator columns
    if (normalized == 'debit credit' ||
        normalized == 'credit debit' ||
        normalized == 'dr cr' ||
        normalized == 'cr dr') {
      return 'type';
    }

    // Explicit guard: ignore serial number / branch columns
    if (normalized == 's no' ||
        normalized == 'sl no' ||
        normalized == 'sr no' ||
        normalized == 'sno' ||
        normalized == 'branch' ||
        normalized == 'branch code' ||
        normalized == 'init br') {
      return null;
    }

    String? bestMatch;
    int bestScore = 0;

    for (final entry in fieldAliases.entries) {
      for (final alias in entry.value) {
        final normAlias = normalize(alias);
        if (normAlias.isEmpty) continue;

        int score = 0;

        if (normalized == normAlias) {
          score = 100 + normAlias.length;
        } else if (normalized.startsWith('$normAlias ') ||
            normalized.endsWith(' $normAlias')) {
          score = 50 + normAlias.length;
        } else if (normAlias.length >= 4 && normalized.contains(normAlias)) {
          score = 10 + normAlias.length;
        }

        if (score > bestScore) {
          bestScore = score;
          bestMatch = entry.key;
        }
      }
    }

    return bestScore > 0 ? bestMatch : null;
  }
}
