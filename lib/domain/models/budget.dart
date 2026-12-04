/// A spending limit for one expense category, per pay cycle.
///
/// A [fixed] budget is a cost paid in one go each cycle (rent, Netflix,
/// Spotify): it is either paid or not, so it is never spread per day.
class Budget {
  const Budget({
    required this.id,
    required this.categoryName,
    required this.categoryIcon,
    required this.categoryColor,
    required this.limit,
    this.rolloverFrom,
    this.fixed = false,
  });

  final String id;

  /// Matches `Transaction.categoryName`.
  final String categoryName;
  final String categoryIcon;
  final int categoryColor;

  /// Limit for each pay cycle, positive.
  final double limit;

  /// When set, what is left at the end of each pay cycle (or what went
  /// over) carries into the next one. The start of the pay cycle in which
  /// carrying over was switched on: cycles from then on count.
  final DateTime? rolloverFrom;

  /// Whether leftovers carry into the next pay cycle.
  bool get rollsOver => rolloverFrom != null;

  /// Paid in one go each cycle (rent, subscriptions): shown as paid or not
  /// paid, with no daily pace, and kept aside from what is safe to spend
  /// until it is paid. A fixed budget never carries over.
  final bool fixed;

  /// A copy with the given fields changed. Pass [clearRollover] to switch
  /// carrying over off.
  Budget copyWith({
    String? id,
    String? categoryName,
    String? categoryIcon,
    int? categoryColor,
    double? limit,
    DateTime? rolloverFrom,
    bool clearRollover = false,
    bool? fixed,
  }) => Budget(
    id: id ?? this.id,
    categoryName: categoryName ?? this.categoryName,
    categoryIcon: categoryIcon ?? this.categoryIcon,
    categoryColor: categoryColor ?? this.categoryColor,
    limit: limit ?? this.limit,
    rolloverFrom: clearRollover ? null : rolloverFrom ?? this.rolloverFrom,
    fixed: fixed ?? this.fixed,
  );

  @override
  bool operator ==(Object other) =>
      other is Budget &&
      other.id == id &&
      other.categoryName == categoryName &&
      other.categoryIcon == categoryIcon &&
      other.categoryColor == categoryColor &&
      other.limit == limit &&
      other.rolloverFrom == rolloverFrom &&
      other.fixed == fixed;

  @override
  int get hashCode => Object.hash(
    id,
    categoryName,
    categoryIcon,
    categoryColor,
    limit,
    rolloverFrom,
    fixed,
  );

  @override
  String toString() =>
      'Budget($categoryName, limit: $limit'
      '${rollsOver ? ', rolls over' : ''}'
      '${fixed ? ', fixed' : ''})';
}
