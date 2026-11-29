import 'package:flutter_expensetracker/domain/models/receipt_scan.dart';
import 'package:flutter_expensetracker/utils/receipt_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lays out [rows] as a receipt photo: each row 40px below the last, its
/// parts spread across the width as separate lines (the way the text
/// reader returns columns).
List<ReceiptLine> receipt(List<List<String>> rows) => [
  for (var r = 0; r < rows.length; r++)
    for (var c = 0; c < rows[r].length; c++)
      ReceiptLine(
        text: rows[r][c],
        left: c * 400.0,
        // A slight tilt, as in a real photo.
        top: r * 40.0 + c * 4,
        right: c * 400.0 + 300,
        bottom: r * 40.0 + c * 4 + 30,
      ),
];

void main() {
  final now = DateTime(2026, 11, 29, 20);

  ReceiptScan parse(List<List<String>> rows) =>
      ReceiptParser.parse(receipt(rows), now: now);

  group('rows', () {
    test('joins columns on the same line, left to right', () {
      final lines = [
        const ReceiptLine(
          text: '245.50',
          left: 500,
          top: 102,
          right: 600,
          bottom: 130,
        ),
        const ReceiptLine(
          text: 'TOTAL',
          left: 10,
          top: 100,
          right: 100,
          bottom: 128,
        ),
        const ReceiptLine(
          text: 'SHOPRITE',
          left: 10,
          top: 10,
          right: 200,
          bottom: 40,
        ),
      ];
      expect(ReceiptParser.rowsOf(lines), ['SHOPRITE', 'TOTAL  245.50']);
    });
  });

  group('amounts', () {
    test('reads decimals, thousands and currency amounts', () {
      expect(ReceiptParser.amountsIn('2 x 12.50  25.00'), [12.5, 25.0]);
      expect(ReceiptParser.amountsIn('TOTAL K1,245.50'), [1245.5]);
      expect(ReceiptParser.amountsIn('PAID K250'), [250]);
      expect(ReceiptParser.amountsIn('ZMW 1,200'), [1200]);
    });

    test('ignores dates, times and long numbers', () {
      expect(ReceiptParser.amountsIn('12.11.26 14:32'), isEmpty);
      expect(ReceiptParser.amountsIn('TPIN 1002345678'), isEmpty);
      expect(ReceiptParser.amountsIn('PACK 250'), isEmpty);
    });
  });

  group('a supermarket slip', () {
    final scan = parse([
      ['SHOPRITE MANDA HILL'],
      ['TPIN 1001234567'],
      ['TAX INVOICE'],
      ['BREAD WHITE 700G', '24.99'],
      ['MILK 2L', '2', '45.00'],
      ['SUGAR 2KG', '62.50'],
      ['SUBTOTAL', '177.49'],
      ['VAT 16%', '24.48'],
      ['TOTAL', '177.49'],
      ['CASH', '200.00'],
      ['CHANGE', '22.51'],
      ['24/11/2026', '18:05', 'TILL 4'],
    ]);

    test('takes the total, not the cash or change', () {
      expect(scan.total, 177.49);
    });

    test('names the shop and its category', () {
      expect(scan.shop, 'Shoprite');
      expect(scan.categoryHint, 'Groceries');
    });

    test('reads the date and time', () {
      expect(scan.date, DateTime(2026, 11, 24, 18, 5));
    });
  });

  test('prefers a strong label over a plain total', () {
    final scan = parse([
      ['Kalingalinga Hardware'],
      ['Cement 50kg', '3', '480.00'],
      ['Total', '480.00'],
      ['Delivery', '50.00'],
      ['Amount due', '530.00'],
    ]);
    expect(scan.total, 530);
    expect(scan.shop, 'Kalingalinga Hardware');
  });

  test('keeps a total that includes VAT', () {
    final scan = parse([
      ['PICK N PAY'],
      ['TOTAL (INCL VAT)', 'K312.40'],
      ['VAT AMOUNT', '43.09'],
    ]);
    expect(scan.total, 312.4);
    expect(scan.shop, 'Pick n Pay');
  });

  test('takes the amount printed below its label', () {
    final scan = parse([
      ['CAFE MOJO'],
      ['GRAND TOTAL'],
      ['K 186.00'],
      ['THANK YOU'],
    ]);
    expect(scan.total, 186);
    expect(scan.categoryHint, 'Eating out');
  });

  test('falls back to the largest amount without a label', () {
    final scan = parse([
      ['Mama Bupe Stores'],
      ['Tomatoes', '15.00'],
      ['Onions', '20.00'],
      ['35.00'],
    ]);
    expect(scan.total, 35);
  });

  test('a fuel receipt is transport', () {
    final scan = parse([
      ['PUMA ENERGY'],
      ['ULP 95', '20.15 L', '600.00'],
      ['TOTAL', '600.00'],
    ]);
    expect(scan.shop, 'Puma');
    expect(scan.categoryHint, 'Transport');
  });

  test('skips header lines that are not the name', () {
    final scan = parse([
      ['TAX INVOICE'],
      ['Tel: 0977 123456'],
      ['GREEN LEAF GROCERS'],
      ['Total', '90.00'],
    ]);
    expect(scan.shop, 'Green Leaf Grocers');
    expect(scan.categoryHint, 'Groceries');
  });

  group('dates', () {
    DateTime? dateOf(String row) => parse([
      ['SPAR'],
      [row],
    ]).date;

    test('reads day-first and written dates', () {
      expect(dateOf('Date: 03/11/2026 09:15'), DateTime(2026, 11, 3, 9, 15));
      expect(dateOf('2026-11-20 13:40:12'), DateTime(2026, 11, 20, 13, 40));
      expect(dateOf('12 Nov 2026 2:30 PM'), DateTime(2026, 11, 12, 14, 30));
      expect(dateOf('Nov 5, 2026'), DateTime(2026, 11, 5, 12));
      expect(dateOf('21.11.26'), DateTime(2026, 11, 21, 12));
    });

    test('reads month first only when day first is impossible', () {
      expect(dateOf('11/25/2026'), DateTime(2026, 11, 25, 12));
    });

    test('uses now for a receipt from today without a time', () {
      expect(dateOf('29/11/2026'), now);
    });

    test('ignores future, very old and impossible dates', () {
      expect(dateOf('30/12/2026'), isNull);
      expect(dateOf('01/01/2020'), isNull);
      expect(dateOf('31/02/2026'), isNull);
    });

    test('does not read an item as a date', () {
      final scan = parse([
        ['SPAR'],
        ['2 MARGARINE', '25.00'],
      ]);
      expect(scan.date, isNull);
    });
  });

  test('nothing readable gives an empty scan', () {
    expect(ReceiptParser.parse(const [], now: now).isEmpty, isTrue);
    expect(
      parse([
        ['~~~'],
        ['..'],
      ]).isEmpty,
      isTrue,
    );
  });

  test('tidies names', () {
    expect(
      ReceiptParser.tidyName('** KABULONGA  MINI MART **'),
      'Kabulonga Mini Mart',
    );
    expect(ReceiptParser.tidyName('ABC Traders LTD.'), 'ABC Traders LTD.');
  });
}
