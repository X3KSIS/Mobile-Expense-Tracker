import 'package:flutter_expensetracker/domain/models/bill.dart';
import 'package:flutter_expensetracker/domain/models/bill_match.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 11, 29, 10);

  Bill bill(String id, String name, DateTime due) => Bill(
    id: id,
    name: name,
    amount: 450,
    categoryName: 'Subscriptions',
    categoryIcon: 'other',
    categoryColor: 0,
    walletId: 'w-cash',
    cadence: BillCadence.monthly,
    nextDue: due,
    anchorDay: due.day,
  );

  final dstv = bill('dstv', 'DStv Compact', DateTime(2026, 12, 3));
  final zesco = bill('zesco', 'ZESCO prepaid', DateTime(2026, 11, 20));
  final rent = bill('rent', 'Rent', DateTime(2027, 1, 1));
  final bills = [dstv, zesco, rent];

  Bill? find(String title, {DateTime? date}) =>
      BillMatch.find(title: title, date: date ?? today, bills: bills);

  test('a word of the bill name in the title matches, in any case', () {
    expect(find('DSTV'), dstv);
    expect(find('dstv compact renewal'), dstv);
    expect(find('Zesco units'), zesco);
  });

  test('spaces and punctuation in the title do not get in the way', () {
    expect(find('DS TV'), dstv);
    expect(find('Z.E.S.C.O'), zesco);
  });

  test('overdue bills match; bills due more than a week away do not', () {
    expect(find('ZESCO'), zesco, reason: '9 days overdue');
    expect(find('Rent'), isNull, reason: 'due in a month');
    expect(find('Rent', date: DateTime(2026, 12, 27)), rent);
  });

  test('short or filler words alone never match', () {
    expect(find(''), isNull);
    expect(find('TV'), isNull);
    expect(
      BillMatch.find(
        title: 'Phone bill payment',
        date: today,
        bills: [bill('water', 'Water bill', DateTime(2026, 12, 1))],
      ),
      isNull,
    );
  });

  test('the bill sharing most words wins, then the soonest due', () {
    final basic = bill('basic', 'DStv Access', DateTime(2026, 11, 30));
    final both = [dstv, basic];
    expect(
      BillMatch.find(title: 'DStv Compact', date: today, bills: both),
      dstv,
    );
    expect(BillMatch.find(title: 'DStv', date: today, bills: both), basic);
  });

  test('a bill covers payments with its name or one of its words', () {
    expect(BillMatch.covers(bills, 'DStv Compact'), isTrue);
    expect(BillMatch.covers(bills, 'DSTV'), isTrue);
    expect(BillMatch.covers(bills, 'Rent'), isTrue, reason: 'any due date');
    expect(BillMatch.covers(bills, 'Shoprite'), isFalse);
    expect(BillMatch.covers(const [], 'DStv'), isFalse);
  });

  test('bills add up to a monthly cost by how often they come', () {
    Bill every(BillCadence cadence, double amount) => bill(
      'x',
      'X',
      DateTime(2026, 12, 1),
    ).copyWith(cadence: cadence, amount: amount);
    expect(
      BillMatch.monthlyTotal([
        every(BillCadence.monthly, 450),
        every(BillCadence.weekly, 120),
        every(BillCadence.yearly, 2400),
      ]),
      closeTo(450 + 120 * 52 / 12 + 200, 0.001),
    );
  });
}
