import '../domain/models/receipt_scan.dart';

/// Reads the total, shop and date from the text on a photo of a receipt
/// or invoice.
///
/// Receipts differ a lot, so this doesn't match templates. It puts the
/// lines back into rows (a label and its amount are often read as
/// separate columns), takes the amount beside the strongest "total"
/// label, the shop from a list of well-known names or the first line of
/// the header, and the first sensible date.
abstract final class ReceiptParser {
  /// Amounts above this are misreads.
  static const double maxAmount = 10000000;

  /// Dates older than this are misreads (or an old receipt the user can
  /// date by hand).
  static const int maxAgeDays = 730;

  static ReceiptScan parse(List<ReceiptLine> lines, {required DateTime now}) {
    final rows = rowsOf(lines);
    if (rows.isEmpty) return const ReceiptScan();
    final known = _knownShop(rows);
    final shop = known?.name ?? _headerShop(rows);
    return ReceiptScan(
      total: _total(rows),
      shop: shop,
      date: _date(rows, now),
      categoryHint: known?.category ?? _categoryFromWords(rows),
    );
  }

  /// Joins lines that sit side by side into rows, top to bottom, each
  /// row's parts left to right and separated by two spaces.
  static List<String> rowsOf(List<ReceiptLine> lines) {
    final sorted = [
      for (final l in lines)
        if (l.text.trim().isNotEmpty) l,
    ]..sort((a, b) => a.centerY.compareTo(b.centerY));
    final rows = <List<ReceiptLine>>[];
    for (final line in sorted) {
      final row = rows.isEmpty ? null : rows.last;
      if (row != null) {
        final first = row.first;
        final reach =
            (first.height > line.height ? first.height : line.height) / 2;
        if ((line.centerY - first.centerY).abs() <= reach) {
          row.add(line);
          continue;
        }
      }
      rows.add([line]);
    }
    return [
      for (final row in rows)
        ([...row]..sort((a, b) => a.left.compareTo(b.left)))
            .map((l) => l.text.replaceAll(RegExp(r'\s+'), ' ').trim())
            .join('  '),
    ];
  }

  // ---------------------------------------------------------------- total

  // Two decimals ("245.50", "1,245.50"), not part of a dotted date
  // ("12.11.26") or a longer number.
  static final RegExp _decimalAmount = RegExp(
    r'(?<![\d.,])(\d{1,3}(?:,\d{3})+|\d+)[.,](\d{2})(?![.,]?\d)',
  );

  // A whole amount with a currency in front ("K250", "ZMW 1,200").
  static final RegExp _currencyAmount = RegExp(
    r'\b(?:ZMW|ZK|K)\s?(\d{1,3}(?:,\d{3})+|\d+)(?![.,]?\d)',
    caseSensitive: false,
  );

  /// Labels for what was paid, strongest first.
  static final List<RegExp> _totalLabels = [
    RegExp(
      r'\b(GRAND TOTAL|TOTAL DUE|AMOUNT DUE|BALANCE DUE|TOTAL PAYABLE|'
      r'AMOUNT PAYABLE|TOTAL AMOUNT|TOTAL TO PAY|NET TOTAL|INVOICE TOTAL|'
      r'TOTAL INCL)',
    ),
    RegExp(r'\bTOTAL\b'),
    RegExp(r'\b(AMOUNT|AMT|TO PAY|DUE)\b'),
  ];

  // Rows whose amount is not what was paid.
  static final RegExp _notTotal = RegExp(
    r'(SUB\s?-?\s?TOTAL|\b(EXCL|EXCLUSIVE|ITEMS?|QTY|QUANTITY|CHANGE|'
    r'TENDER(ED)?|CASH|CARD|SAVINGS?|SAVED|DISCOUNTS?|ROUNDING|POINTS|'
    r'BALANCE (B/?F|BROUGHT|AFTER)|PAID)\b)',
  );
  static final RegExp _taxWord = RegExp(r'\b(VAT|TAX|LEVY|TOT)\b');
  static final RegExp _inclusive = RegExp(r'\bINCL');
  static final RegExp _letters = RegExp('[A-Z]{2,}');

  static bool _excluded(String row) {
    if (_notTotal.hasMatch(row)) return true;
    return _taxWord.hasMatch(row) && !_inclusive.hasMatch(row);
  }

  /// The amounts in [row], left to right.
  static List<double> amountsIn(String row) {
    final found = <(int, double)>[];
    for (final m in _decimalAmount.allMatches(row)) {
      final value = double.tryParse(
        '${m.group(1)!.replaceAll(',', '')}.${m.group(2)}',
      );
      if (value != null) found.add((m.start, value));
    }
    for (final m in _currencyAmount.allMatches(row)) {
      final overlaps = _decimalAmount
          .allMatches(row)
          .any((d) => d.start < m.end && m.start < d.end);
      if (overlaps) continue;
      final value = double.tryParse(m.group(1)!.replaceAll(',', ''));
      if (value != null) found.add((m.start, value));
    }
    found.sort((a, b) => a.$1.compareTo(b.$1));
    return [
      for (final (_, v) in found)
        if (v > 0 && v <= maxAmount) v,
    ];
  }

  static double? _total(List<String> rows) {
    final upper = [for (final r in rows) r.toUpperCase()];
    for (final label in _totalLabels) {
      final candidates = <double>[];
      for (var i = 0; i < upper.length; i++) {
        final row = upper[i];
        if (!label.hasMatch(row) || _excluded(row)) continue;
        final here = amountsIn(row);
        if (here.isNotEmpty) {
          candidates.add(here.last);
        } else if (i + 1 < upper.length) {
          // The amount printed on the line below its label.
          final next = upper[i + 1];
          final below = amountsIn(next);
          final bare = next.replaceAll(RegExp(r'\b(ZMW|ZK|K)\b'), '');
          if (below.isNotEmpty && !_letters.hasMatch(bare)) {
            candidates.add(below.last);
          }
        }
      }
      if (candidates.isNotEmpty) {
        return candidates.reduce((a, b) => a > b ? a : b);
      }
    }
    // No label: the largest amount not marked as something else.
    double? largest;
    for (final row in upper) {
      if (_excluded(row)) continue;
      for (final a in amountsIn(row)) {
        if (largest == null || a > largest) largest = a;
      }
    }
    return largest;
  }

  // ----------------------------------------------------------------- shop

  /// Well-known shops: how they appear, their name, and their category.
  static final List<(RegExp, String, String?)> _shops = [
    (RegExp(r'SHOP\s?RITE'), 'Shoprite', 'Groceries'),
    (RegExp(r"PICK\s?'?N'?\s?PAY|PICKNPAY"), 'Pick n Pay', 'Groceries'),
    (RegExp(r'\b(SUPER)?SPAR\b'), 'Spar', 'Groceries'),
    (RegExp(r'\bCHOPPIES\b'), 'Choppies', 'Groceries'),
    (RegExp(r'\bCHECKERS\b'), 'Checkers', 'Groceries'),
    (RegExp(r'FOOD\s?LOVER'), "Food Lover's Market", 'Groceries'),
    (RegExp(r'\bMELISA\b'), 'Melisa', 'Groceries'),
    (RegExp(r'\bCHEERS\b'), 'Cheers', 'Groceries'),
    (RegExp(r'\bFRESH\s?MART\b'), 'Freshmart', 'Groceries'),
    (RegExp(r'\bGAME\s?(STORES?)?\b'), 'Game', null),
    (RegExp(r'HUNGRY\s?LION'), 'Hungry Lion', 'Eating out'),
    (RegExp(r'\bKFC\b'), 'KFC', 'Eating out'),
    (RegExp(r'PIZZA\s?INN'), 'Pizza Inn', 'Eating out'),
    (RegExp(r'CHICKEN\s?INN'), 'Chicken Inn', 'Eating out'),
    (RegExp(r'\bDEBONAIRS\b'), 'Debonairs', 'Eating out'),
    (RegExp(r'\bSTEERS\b'), 'Steers', 'Eating out'),
    (RegExp(r"\bNANDO'?S\b"), "Nando's", 'Eating out'),
    (RegExp(r'MUGG\s?(&|AND)\s?BEAN'), 'Mugg & Bean', 'Eating out'),
    (RegExp(r'\bPUMA\b'), 'Puma', 'Transport'),
    (RegExp(r'TOTAL\s?ENERGIES|TOTAL ZAMBIA'), 'TotalEnergies', 'Transport'),
    (RegExp(r'\bENGEN\b'), 'Engen', 'Transport'),
    (RegExp(r'MOUNT\s?MERU|\bMERU\b'), 'Mount Meru', 'Transport'),
    (RegExp(r'\bRUBIS\b'), 'Rubis', 'Transport'),
    (RegExp(r'LAKE\s?PETROLEUM'), 'Lake Petroleum', 'Transport'),
    (RegExp(r'\bZESCO\b'), 'ZESCO', 'Utilities'),
  ];

  static ({String name, String? category})? _knownShop(List<String> rows) {
    for (final row in rows) {
      final upper = row.toUpperCase();
      for (final (pattern, name, category) in _shops) {
        if (pattern.hasMatch(upper)) return (name: name, category: category);
      }
    }
    return null;
  }

  // Header lines that are not the shop's name.
  static final RegExp _headerNoise = RegExp(
    r'\b(TAX INVOICE|INVOICE|RECEIPT|CASH SALE|SLIP|WELCOME|'
    r'THANK|TPIN|TIN|VAT|REG|TEL|PHONE|CELL|MOBILE|FAX|EMAIL|E-MAIL|'
    r'DATE|TIME|TILL|CASHIER|OPERATOR|BRANCH|P\.?\s?O\.?\s?BOX|BOX|PLOT|'
    r'STAND|ROAD|RD|STREET|ST|AVENUE|AVE|COPY|ORIGINAL|DUPLICATE|NO)\b|'
    r'WWW|HTTP|@|\.COM',
  );

  static String? _headerShop(List<String> rows) {
    for (final row in rows.take(5)) {
      final upper = row.toUpperCase();
      if (_headerNoise.hasMatch(upper)) continue;
      final letters = RegExp('[A-Za-z]').allMatches(row).length;
      final visible = row.replaceAll(' ', '').length;
      if (letters < 3 || letters < visible * 0.6) continue;
      return tidyName(row);
    }
    return null;
  }

  /// Trims [raw] for use as a title: single spaces, no stray symbols at
  /// the ends, all-capitals words in title case (short ones such as "LTD"
  /// or "ABC" stay as they are), at most 40 characters.
  static String tidyName(String raw) {
    var name = raw
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[^A-Za-z0-9]+|[^A-Za-z0-9).]+$'), '')
        .trim();
    final letter = RegExp('[A-Za-z]');
    name = name
        .split(' ')
        .map((w) {
          final letters = letter.allMatches(w).length;
          if (letters <= 3 || w != w.toUpperCase()) return w;
          return w[0] + w.substring(1).toLowerCase();
        })
        .join(' ');
    return name.length <= 40 ? name : name.substring(0, 40).trim();
  }

  static final List<(RegExp, String)> _categoryWords = [
    (
      RegExp(
        r'\b(PETROL|DIESEL|UNLEADED|ULP|FUEL|FILLING STATION|SERVICE STATION)\b',
      ),
      'Transport',
    ),
    (RegExp(r'\b(SUPERMARKET|GROCER(Y|S|IES)?|HYPERMARKET)\b'), 'Groceries'),
    (RegExp(r'\b(PHARMACY|CHEMIST|CLINIC|HOSPITAL|MEDICAL)\b'), 'Health'),
    (
      RegExp(r'\b(RESTAURANT|CAFE|TAKE ?AWAY|GRILL|BISTRO|DINER)\b'),
      'Eating out',
    ),
    (RegExp(r'\b(SCHOOL|ACADEMY|COLLEGE|UNIVERSITY|TUITION)\b'), 'Education'),
  ];

  static String? _categoryFromWords(List<String> rows) {
    final text = rows.join('\n').toUpperCase();
    for (final (pattern, category) in _categoryWords) {
      if (pattern.hasMatch(text)) return category;
    }
    return null;
  }

  // ----------------------------------------------------------------- date

  static const List<String> _months = [
    'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', //
    'NOV', 'DEC',
  ];

  // Whole month names or their short forms only, so an item such as
  // "2 MARGARINE 25.00" is not read as 2 March 2025.
  static const String _monthWord =
      '(JANUARY|JAN|FEBRUARY|FEB|MARCH|MAR|APRIL|APR|MAY|JUNE|JUN|JULY|JUL|'
      'AUGUST|AUG|SEPTEMBER|SEPT|SEP|OCTOBER|OCT|NOVEMBER|NOV|DECEMBER|DEC)'
      r'\.?(?![A-Z])';

  static int _monthOf(String word) => _months.indexOf(word.substring(0, 3)) + 1;

  static final RegExp _ymd = RegExp(r'\b(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})\b');
  static final RegExp _dmy = RegExp(
    r'\b(\d{1,2})[-/.](\d{1,2})[-/.](\d{4}|\d{2})(?![.,]?\d)',
  );
  static final RegExp _dMonY = RegExp(
    r'\b(\d{1,2})(?:ST|ND|RD|TH)?[\s\-/.]*' +
        _monthWord +
        r'[\s\-/.,]*(\d{4}|\d{2})(?![.,]?\d)',
  );
  static final RegExp _monDY = RegExp(
    r'\b' + _monthWord + r'\s+(\d{1,2})(?:ST|ND|RD|TH)?,?\s+(\d{4})\b',
  );
  static final RegExp _time = RegExp(
    r'\b([01]?\d|2[0-3])[:h]([0-5]\d)(?::[0-5]\d)?\s*(AM|PM)?\b',
  );

  static DateTime? _date(List<String> rows, DateTime now) {
    final upper = [for (final r in rows) r.toUpperCase()];
    for (var i = 0; i < upper.length; i++) {
      final day = _dayIn(upper[i], now);
      if (day == null) continue;
      final time = _timeIn(upper[i]) ?? _firstTime(upper);
      final today = DateTime(now.year, now.month, now.day);
      if (time == null) {
        return day == today ? now : day.add(const Duration(hours: 12));
      }
      final dated = DateTime(day.year, day.month, day.day, time.$1, time.$2);
      return dated.isAfter(now) ? now : dated;
    }
    return null;
  }

  static DateTime? _dayIn(String row, DateTime now) {
    for (final m in _ymd.allMatches(row)) {
      final d = _valid(
        int.parse(m.group(1)!),
        int.parse(m.group(2)!),
        int.parse(m.group(3)!),
        now,
      );
      if (d != null) return d;
    }
    for (final m in _dmy.allMatches(row)) {
      final a = int.parse(m.group(1)!);
      final b = int.parse(m.group(2)!);
      final year = _year(m.group(3)!);
      // Day first, as in Zambia; month first only when that's the one
      // that makes sense.
      final d = _valid(year, b, a, now) ?? _valid(year, a, b, now);
      if (d != null) return d;
    }
    for (final m in _dMonY.allMatches(row)) {
      final d = _valid(
        _year(m.group(3)!),
        _monthOf(m.group(2)!),
        int.parse(m.group(1)!),
        now,
      );
      if (d != null) return d;
    }
    for (final m in _monDY.allMatches(row)) {
      final d = _valid(
        int.parse(m.group(3)!),
        _monthOf(m.group(1)!),
        int.parse(m.group(2)!),
        now,
      );
      if (d != null) return d;
    }
    return null;
  }

  static int _year(String text) {
    final year = int.parse(text);
    return text.length == 2 ? 2000 + year : year;
  }

  /// The day, when it exists and is neither in the future nor more than
  /// [maxAgeDays] ago.
  static DateTime? _valid(int year, int month, int day, DateTime now) {
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final date = DateTime(year, month, day);
    if (date.month != month || date.day != day) return null;
    final today = DateTime(now.year, now.month, now.day);
    if (date.isAfter(today)) return null;
    if (today.difference(date).inDays > maxAgeDays) return null;
    return date;
  }

  static (int, int)? _timeIn(String row) {
    for (final m in _time.allMatches(row)) {
      var hour = int.parse(m.group(1)!);
      final minute = int.parse(m.group(2)!);
      final half = m.group(3);
      if (half != null) {
        if (hour < 1 || hour > 12) continue;
        hour = hour % 12 + (half == 'PM' ? 12 : 0);
      }
      return (hour, minute);
    }
    return null;
  }

  static (int, int)? _firstTime(List<String> rows) {
    for (final row in rows) {
      final time = _timeIn(row);
      if (time != null) return time;
    }
    return null;
  }
}
