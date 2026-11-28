import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_expensetracker/ui/core/themes/theme.dart';
import 'package:flutter_expensetracker/ui/reports/view_models/reports_view_model.dart';
import 'package:flutter_expensetracker/ui/reports/widgets/report_kpis.dart';
import 'package:flutter_expensetracker/ui/reports/widgets/spending_trend_chart.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The real font: the test font's line height hid a 1px overflow.
  setUpAll(() async {
    final loader = FontLoader('PlusJakartaSans');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      final bytes = File('assets/fonts/PlusJakartaSans-$weight.ttf')
          .readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  });

  Future<void> pump(WidgetTester tester, Widget child, {double scale = 1}) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: Padding(padding: const EdgeInsets.all(22), child: child),
            ),
          ),
        ),
      );

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('the tallest selected column fits at text size x$scale', (
      tester,
    ) async {
      final nov = DateTime(2026, 11);
      await pump(
        tester,
        SpendingTrendChart(
          months: [
            MonthTotals(month: DateTime(2026, 9), income: 0, expenses: 900),
            MonthTotals(month: DateTime(2026, 10), income: 0, expenses: 0),
            MonthTotals(month: nov, income: 5000, expenses: 8000),
          ],
          selected: nov,
          onSelected: (_) {},
        ),
        scale: scale,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // The column's value label and the top of the axis.
      expect(find.text('8K'), findsNWidgets(2));
    });
  }

  testWidgets('an empty previous month says nothing was recorded', (
    tester,
  ) async {
    await pump(
      tester,
      ReportKpis(
        current: MonthTotals(
          month: DateTime(2026, 11),
          income: 5000,
          expenses: 800,
        ),
        previous: MonthTotals(
          month: DateTime(2026, 10),
          income: 0,
          expenses: 0,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nothing recorded in Oct'), findsNWidgets(3));
  });

  testWidgets('a figure that was zero in a month with data says so', (
    tester,
  ) async {
    await pump(
      tester,
      ReportKpis(
        current: MonthTotals(
          month: DateTime(2026, 11),
          income: 5000,
          expenses: 800,
        ),
        previous: MonthTotals(
          month: DateTime(2026, 10),
          income: 0,
          expenses: 600,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('ZMW 0.00 in Oct'), findsOneWidget);
    expect(find.text('Up 33% vs Oct'), findsOneWidget);
  });
}
