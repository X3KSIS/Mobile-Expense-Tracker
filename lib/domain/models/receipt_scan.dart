/// One line of text read from a photo, with where it sits on the image
/// (in pixels, top-left origin). Positions let a receipt's columns be put
/// back together: "TOTAL" on the left and its amount on the right are
/// often read as separate lines.
class ReceiptLine {
  const ReceiptLine({
    required this.text,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final String text;
  final double left;
  final double top;
  final double right;
  final double bottom;

  double get height => bottom - top;

  double get centerY => (top + bottom) / 2;

  @override
  bool operator ==(Object other) =>
      other is ReceiptLine &&
      other.text == text &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(text, left, top, right, bottom);

  @override
  String toString() => 'ReceiptLine($text)';
}

/// The details read from a photo of a receipt or invoice. Any of them can
/// be missing; the user checks them on the form before saving.
class ReceiptScan {
  const ReceiptScan({this.total, this.shop, this.date, this.categoryHint});

  /// What was paid.
  final double? total;

  /// The shop or business, tidied for use as the title.
  final String? shop;

  /// When it was paid; never in the future.
  final DateTime? date;

  /// A default category name for a well-known shop (e.g. "Groceries" for
  /// Shoprite), or null.
  final String? categoryHint;

  /// Whether nothing useful was read.
  bool get isEmpty => total == null && shop == null && date == null;

  @override
  bool operator ==(Object other) =>
      other is ReceiptScan &&
      other.total == total &&
      other.shop == shop &&
      other.date == date &&
      other.categoryHint == categoryHint;

  @override
  int get hashCode => Object.hash(total, shop, date, categoryHint);

  @override
  String toString() =>
      'ReceiptScan(total: $total, shop: $shop, date: $date, '
      'category: $categoryHint)';
}
