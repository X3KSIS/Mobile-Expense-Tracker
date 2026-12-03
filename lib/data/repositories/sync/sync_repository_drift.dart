import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../../../utils/result.dart';
import '../../services/database/app_database.dart';
import '../../services/sync/remote_store.dart';
import '../../services/sync/sync_serializer.dart';
import 'sync_repository.dart';

/// [SyncRepository] between the Drift database and a [RemoteStore]
/// (Supabase).
///
/// Push: rows marked dirty are sent, then marked clean unless they were
/// changed again meanwhile. Pull: rows the server stored after the last
/// pull are applied, except where this device holds a newer unsent edit.
///
/// With a [network] stream (true while the phone has a network), losing
/// the network shows [SyncStatus.offline] at once and getting it back
/// syncs straight away instead of waiting for the next retry.
class SyncRepositoryDrift extends SyncRepository {
  SyncRepositoryDrift(
    this._db,
    this._remote, {
    this.debounce = const Duration(seconds: 2),
    this.interval = const Duration(minutes: 5),
    this.retryAfter = const Duration(minutes: 1),
    this._network,
  }) {
    _tables = [
      _SyncTable<$CategoriesTable, CategoryRow>(
        _db.categories,
        'categories',
        CategoryRow.fromJson,
      ),
      _SyncTable<$WalletsTable, WalletRow>(
        _db.wallets,
        'wallets',
        WalletRow.fromJson,
      ),
      _SyncTable<$TransfersTable, TransferRow>(
        _db.transfers,
        'transfers',
        TransferRow.fromJson,
      ),
      _SyncTable<$TransactionsTable, TransactionRow>(
        _db.transactions,
        'transactions',
        TransactionRow.fromJson,
      ),
      _SyncTable<$BudgetsTable, BudgetRow>(
        _db.budgets,
        'budgets',
        BudgetRow.fromJson,
      ),
      _SyncTable<$BillsTable, BillRow>(_db.bills, 'bills', BillRow.fromJson),
      _SyncTable<$ShoppingListsTable, ShoppingListRow>(
        _db.shoppingLists,
        'shopping_lists',
        ShoppingListRow.fromJson,
      ),
      _SyncTable<$GroceryItemsTable, GroceryItemRow>(
        _db.groceryItems,
        'grocery_items',
        GroceryItemRow.fromJson,
      ),
      _SyncTable<$PriceRecordsTable, PriceRecordRow>(
        _db.priceRecords,
        'price_records',
        PriceRecordRow.fromJson,
      ),
      _SyncTable<$WishItemsTable, WishItemRow>(
        _db.wishItems,
        'wish_items',
        WishItemRow.fromJson,
      ),
      _SyncTable<$DebtsTable, DebtRow>(_db.debts, 'debts', DebtRow.fromJson),
      _SyncTable<$DebtPaymentsTable, DebtPaymentRow>(
        _db.debtPayments,
        'debt_payments',
        DebtPaymentRow.fromJson,
      ),
      _SyncTable<$DetectedPaymentsTable, DetectedPaymentRow>(
        _db.detectedPayments,
        'detected_payments',
        DetectedPaymentRow.fromJson,
        jsonColumn: 'message',
      ),
      _SyncTable<$AccountLinksTable, AccountLinkRow>(
        _db.accountLinks,
        'account_links',
        AccountLinkRow.fromJson,
      ),
    ];
  }

  final AppDatabase _db;
  final RemoteStore _remote;
  final Stream<bool>? _network;

  /// Wait this long after a local change before syncing, so a burst of
  /// edits goes up together.
  final Duration debounce;

  /// Fetch other devices' changes this often while running.
  final Duration interval;

  /// Try again this long after a failure.
  final Duration retryAfter;

  static const int _pageSize = 500;
  static const SyncSerializer _serializer = SyncSerializer();

  late final List<_SyncTable<Table, DataClass>> _tables;

  SyncStatus _status = SyncStatus.off;
  DateTime? _lastSyncedAt;
  bool _running = false;
  bool _again = false;
  bool _disposed = false;
  Future<Result<void>>? _inFlight;
  StreamSubscription<Set<TableUpdate>>? _localChanges;
  StreamSubscription<bool>? _networkChanges;
  bool _hasNetwork = true;
  Timer? _debounceTimer;
  Timer? _periodic;
  Timer? _retry;

  @override
  SyncStatus get status => _status;

  @override
  DateTime? get lastSyncedAt => _lastSyncedAt;

  @override
  void start() {
    if (_running) return;
    _running = true;
    _localChanges = _db
        .tableUpdates(
          TableUpdateQuery.onAllTables([
            for (final t in _tables) t.table,
            _db.profiles,
          ]),
        )
        .listen((_) => _schedule());
    _periodic = Timer.periodic(interval, (_) => sync());
    _networkChanges = _network?.listen(_onNetwork);
    sync();
  }

  void _onNetwork(bool hasNetwork) {
    final regained = hasNetwork && !_hasNetwork;
    _hasNetwork = hasNetwork;
    if (!_running || _remote.userId == null) return;
    if (!hasNetwork) {
      _setStatus(SyncStatus.offline);
    } else if (regained) {
      sync();
    }
  }

  @override
  void stop() {
    _running = false;
    _localChanges?.cancel();
    _localChanges = null;
    _networkChanges?.cancel();
    _networkChanges = null;
    _debounceTimer?.cancel();
    _periodic?.cancel();
    _retry?.cancel();
    _setStatus(SyncStatus.off);
  }

  void _schedule() {
    if (!_running) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, sync);
  }

  @override
  Future<Result<void>> sync() {
    if (_remote.userId == null) {
      _setStatus(SyncStatus.off);
      return Future.value(const Result.ok(null));
    }
    final inFlight = _inFlight;
    if (inFlight != null) {
      // Changes made during this round go up in the next one.
      _again = true;
      return inFlight;
    }
    return _inFlight = _run();
  }

  Future<Result<void>> _run() async {
    _retry?.cancel();
    _setStatus(SyncStatus.syncing);
    final result = await guard(() async {
      for (final table in _tables) {
        await _push(table);
      }
      await _pushProfile();
      for (final table in _tables) {
        await _pull(table);
      }
      await _pullProfile();
    });
    _inFlight = null;
    if (_disposed) return result;
    switch (result) {
      case Ok():
        _lastSyncedAt = DateTime.now();
        _setStatus(SyncStatus.idle);
        if (_again) {
          _again = false;
          _schedule();
        }
      case Error(:final error):
        debugPrint('Sync failed: $error');
        _setStatus(
          error is RemoteRejectedException
              ? SyncStatus.failed
              : SyncStatus.offline,
        );
        if (_running) _retry = Timer(retryAfter, sync);
    }
    return result;
  }

  // -------------------------------------------------------------------
  // Tables
  // -------------------------------------------------------------------

  Future<void> _push(_SyncTable t) async {
    final rows = await t.dirtyRows(_db);
    if (rows.isEmpty) return;
    final userId = _remote.userId!;
    for (var i = 0; i < rows.length; i += _pageSize) {
      final page = rows.skip(i).take(_pageSize).toList();
      await _remote.push(t.name, [
        for (final row in page) t.toRemote(row, userId),
      ]);
      await t.markClean(_db, page);
    }
  }

  Future<void> _pull(_SyncTable t) async {
    var since = await _cursor(t.name);
    while (true) {
      final rows = await _remote.pull(t.name, since: since, limit: _pageSize);
      if (rows.isEmpty) return;
      await _db.transaction(() async {
        for (final remote in rows) {
          await t.apply(_db, remote);
        }
        since = DateTime.parse(rows.last['updated_at'] as String);
        await _db
            .into(_db.syncCursors)
            .insertOnConflictUpdate(
              SyncCursorsCompanion.insert(
                tableName_: t.name,
                pulledUpTo: since,
              ),
            );
      });
      if (rows.length < _pageSize) return;
    }
  }

  Future<DateTime> _cursor(String table) async {
    final row = await (_db.select(
      _db.syncCursors,
    )..where((c) => c.tableName_.equals(table))).getSingleOrNull();
    return row?.pulledUpTo ?? DateTime.utc(1970);
  }

  // -------------------------------------------------------------------
  // Profile and settings
  // -------------------------------------------------------------------

  Future<ProfileRow?> _localProfile() => (_db.select(
    _db.profiles,
  )..where((p) => p.userId.equals(_remote.userId!))).getSingleOrNull();

  /// Uploads a new photo (or removes a cleared one) before the profile
  /// goes up, so the profile points at a file that exists. Each upload
  /// gets a new name, so other devices notice the change.
  Future<void> _pushPhoto() async {
    final local = await _localProfile();
    if (local == null || !local.avatarDirty) return;
    final userId = _remote.userId!;
    final bytes = local.avatarBytes;
    final previous = local.avatarPath;
    String? path;
    if (bytes != null) {
      path = '$userId/avatar-${DateTime.now().millisecondsSinceEpoch}.jpg';
      await _remote.uploadPhoto(path, bytes);
    }
    await (_db.update(_db.profiles)..where(
          (p) =>
              p.userId.equals(local.userId) &
              p.modifiedAt.equals(local.modifiedAt),
        ))
        .write(
          ProfilesCompanion(
            avatarPath: Value(path),
            avatarDirty: const Value(false),
            dirty: const Value(true),
          ),
        );
    if (previous != null && previous != path) {
      try {
        await _remote.deletePhoto(previous);
      } on Exception {
        // An old file left behind does no harm.
      }
    }
  }

  Future<void> _pushProfile() async {
    await _pushPhoto();
    final local = await _localProfile();
    if (local == null || !local.dirty) return;
    await _remote.pushProfile({
      'name': local.name,
      'phone': local.phone,
      'preferred_name': local.preferredName,
      'payday': local.payday,
      'theme': local.theme,
      'budget_alert_percent': local.budgetAlertPercent,
      'default_wallet_id': local.defaultWalletId,
      'show_habits': local.showHabits,
      'hide_amounts': local.hideAmounts,
      'show_connection_status': local.showConnectionStatus,
      'avatar_path': local.avatarPath,
      'privacy_screen': local.privacyScreen,
      'app_lock': local.appLock,
      'bill_reminder_minutes': local.billReminderMinutes,
      'daily_reminder': local.dailyReminder,
      'reminder_minutes': local.reminderMinutes,
      'bill_reminders': local.billReminders,
      'budget_alerts': local.budgetAlerts,
      'debts_enabled': local.debtsEnabled,
      'notifications_seen_at': local.notificationsSeenAt == null
          ? null
          : _serializer.toJson(local.notificationsSeenAt),
      'modified_at': _serializer.toJson(local.modifiedAt),
    });
    await (_db.update(_db.profiles)..where(
          (p) =>
              p.userId.equals(local.userId) &
              p.modifiedAt.equals(local.modifiedAt),
        ))
        .write(const ProfilesCompanion(dirty: Value(false)));
  }

  Future<void> _pullProfile() async {
    final remote = await _remote.pullProfile();
    final local = await _localProfile();
    if (remote == null || local == null) return;
    final remoteModified = DateTime.parse(remote['modified_at'] as String)
        .toLocal();
    if (local.dirty && local.modifiedAt.isAfter(remoteModified)) return;
    final name = remote['name'] as String? ?? '';
    final phone = remote['phone'] as String?;
    final preferredName = remote['preferred_name'] as String?;
    final username = remote['username'] as String?;
    final payday = (remote['payday'] as num?)?.toInt() ?? 1;
    final theme = remote['theme'] as String? ?? 'system';
    final alert = (remote['budget_alert_percent'] as num?)?.toInt() ?? 80;
    final wallet = remote['default_wallet_id'] as String?;
    final showHabits = remote['show_habits'] as bool? ?? true;
    final hideAmounts = remote['hide_amounts'] as bool? ?? false;
    final showConnection = remote['show_connection_status'] as bool? ?? true;
    final avatarPath = remote['avatar_path'] as String?;
    final privacyScreen = remote['privacy_screen'] as bool? ?? false;
    final appLock = remote['app_lock'] as bool? ?? false;
    final billMinutes =
        (remote['bill_reminder_minutes'] as num?)?.toInt() ?? 8 * 60;
    final dailyReminder = remote['daily_reminder'] as bool? ?? false;
    final reminderMinutes =
        (remote['reminder_minutes'] as num?)?.toInt() ?? 20 * 60;
    final billReminders = remote['bill_reminders'] as bool? ?? false;
    final budgetAlerts = remote['budget_alerts'] as bool? ?? true;
    final debtsEnabled = remote['debts_enabled'] as bool? ?? false;
    final seenAt = switch (remote['notifications_seen_at']) {
      final String value => DateTime.parse(value).toLocal(),
      _ => null,
    };
    final localSeenAt = local.notificationsSeenAt;
    final sameSeenAt = seenAt == null
        ? localSeenAt == null
        : localSeenAt != null && localSeenAt.isAtSameMomentAs(seenAt);
    final photoChanged = !local.avatarDirty && avatarPath != local.avatarPath;
    final unchanged =
        !local.dirty &&
        local.name == name &&
        local.phone == phone &&
        local.preferredName == preferredName &&
        local.username == username &&
        local.payday == payday &&
        local.theme == theme &&
        local.budgetAlertPercent == alert &&
        local.defaultWalletId == wallet &&
        local.showHabits == showHabits &&
        local.hideAmounts == hideAmounts &&
        local.showConnectionStatus == showConnection &&
        !photoChanged &&
        local.privacyScreen == privacyScreen &&
        local.appLock == appLock &&
        local.billReminderMinutes == billMinutes &&
        local.dailyReminder == dailyReminder &&
        local.reminderMinutes == reminderMinutes &&
        local.billReminders == billReminders &&
        local.budgetAlerts == budgetAlerts &&
        local.debtsEnabled == debtsEnabled &&
        sameSeenAt &&
        local.modifiedAt.isAtSameMomentAs(remoteModified);
    // Writing anyway would wake the change watcher and sync again forever.
    if (unchanged) return;
    await (_db.update(
      _db.profiles,
    )..where((p) => p.userId.equals(local.userId))).write(
      ProfilesCompanion(
        name: Value(name),
        phone: Value(phone),
        preferredName: Value(preferredName),
        username: Value(username),
        payday: Value(payday),
        theme: Value(theme),
        budgetAlertPercent: Value(alert),
        defaultWalletId: Value(wallet),
        showHabits: Value(showHabits),
        hideAmounts: Value(hideAmounts),
        showConnectionStatus: Value(showConnection),
        privacyScreen: Value(privacyScreen),
        appLock: Value(appLock),
        billReminderMinutes: Value(billMinutes),
        dailyReminder: Value(dailyReminder),
        reminderMinutes: Value(reminderMinutes),
        billReminders: Value(billReminders),
        budgetAlerts: Value(budgetAlerts),
        debtsEnabled: Value(debtsEnabled),
        notificationsSeenAt: Value(seenAt),
        avatarPath: photoChanged ? Value(avatarPath) : const Value.absent(),
        avatarBytes: photoChanged
            ? Value(
                avatarPath == null
                    ? null
                    : await _remote.downloadPhoto(avatarPath),
              )
            : const Value.absent(),
        modifiedAt: Value(remoteModified),
        dirty: const Value(false),
      ),
    );
  }

  void _setStatus(SyncStatus status) {
    if (_disposed || status == _status) return;
    _status = status;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    stop();
    super.dispose();
  }
}

/// One synced table: its Drift table, server name and row conversions.
class _SyncTable<T extends Table, R extends DataClass> {
  _SyncTable(this.table, this.name, this._fromJson, {this.jsonColumn});

  final TableInfo<T, R> table;
  final String name;
  final R Function(Map<String, dynamic> json, {ValueSerializer? serializer})
  _fromJson;

  /// A column kept as JSON text here and as `jsonb` on the server.
  final String? jsonColumn;

  static const SyncSerializer _serializer = SyncSerializer();

  GeneratedColumn<String> get _id =>
      table.columnsByName['id']! as GeneratedColumn<String>;
  GeneratedColumn<bool> get _dirty =>
      table.columnsByName['dirty']! as GeneratedColumn<bool>;
  GeneratedColumn<DateTime> get _modifiedAt =>
      table.columnsByName['modified_at']! as GeneratedColumn<DateTime>;

  Map<String, Expression> _columns(R row) =>
      (row as Insertable<R>).toColumns(false);

  String _idOf(R row) => (_columns(row)['id']! as Variable<String>).value!;

  DateTime _modifiedAtOf(R row) =>
      (_columns(row)['modified_at']! as Variable<DateTime>).value!;

  bool _isDirty(R row) =>
      (_columns(row)['dirty']! as Variable<bool>).value ?? false;

  Future<List<R>> dirtyRows(AppDatabase db) =>
      (db.select(table)..where((_) => _dirty.equals(true))).get();

  /// Marks [rows] clean, except those changed again since they were read.
  Future<void> markClean(AppDatabase db, List<R> rows) => db.batch((batch) {
    for (final row in rows) {
      batch.update(
        table,
        RawValuesInsertable<R>({'dirty': const Constant(false)}),
        where: (_) =>
            _id.equals(_idOf(row)) & _modifiedAt.equals(_modifiedAtOf(row)),
      );
    }
  });

  /// Stores the server's [remote] row, unless this device holds a newer
  /// unsent edit of it (which goes up on the next push).
  Future<void> apply(AppDatabase db, Map<String, dynamic> remote) async {
    final local = await (db.select(
      table,
    )..where((_) => _id.equals(remote['id'] as String))).getSingleOrNull();
    final row = fromRemote(remote);
    if (local != null) {
      if (_isDirty(local)) {
        final remoteModified = DateTime.parse(remote['modified_at'] as String);
        if (_modifiedAtOf(local).isAfter(remoteModified)) return;
      } else if (_sameRow(local, row)) {
        // The server sending back exactly what this device already has
        // (what it pushed, or pulled before). Writing it again would
        // change nothing but would wake every screen watching the table
        // into reloading. Compared by content, not by modifiedAt: times
        // are stored to the second, so two changes can share one.
        return;
      }
    }
    await db.into(table).insertOnConflictUpdate(row as Insertable<R>);
  }

  /// Whether [a] and [b] hold the same values, as the database stores
  /// them.
  bool _sameRow(R a, R b) {
    final left = _columns(a);
    final right = _columns(b);
    if (left.length != right.length) return false;
    for (final MapEntry(:key, :value) in left.entries) {
      final other = right[key];
      if (value is! Variable || other is! Variable) return false;
      final x = value.value;
      final y = other.value;
      if (x is DateTime && y is DateTime) {
        if (!x.isAtSameMomentAs(y)) return false;
      } else if (x is Uint8List && y is Uint8List) {
        if (!_sameBytes(x, y)) return false;
      } else if (x != y) {
        return false;
      }
    }
    return true;
  }

  static bool _sameBytes(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// The row as the server stores it.
  Map<String, dynamic> toRemote(R row, String userId) {
    final json = row.toJson(serializer: _serializer);
    final out = <String, dynamic>{'user_id': userId};
    for (final MapEntry(:key, :value) in json.entries) {
      if (key == 'dirty') continue;
      final column = snakeCase(key);
      out[column] = column == jsonColumn && value is String
          ? jsonDecode(value)
          : value;
    }
    return out;
  }

  /// The server's row as a local row, clean.
  R fromRemote(Map<String, dynamic> remote) {
    final json = <String, dynamic>{'dirty': false};
    for (final MapEntry(:key, :value) in remote.entries) {
      if (key == 'user_id' || key == 'updated_at') continue;
      json[camelCase(key)] = key == jsonColumn && value is! String
          ? jsonEncode(value)
          : value;
    }
    return _fromJson(json, serializer: _serializer);
  }
}
