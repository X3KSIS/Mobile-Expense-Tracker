import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/repositories/account_link/account_link_repository.dart';
import '../data/repositories/account_link/account_link_repository_api.dart';
import '../data/repositories/app_lock/app_lock_repository.dart';
import '../data/repositories/app_lock/app_lock_repository_device.dart';
import '../data/repositories/auth/auth_repository.dart';
import '../data/repositories/auth/auth_repository_supabase.dart';
import '../data/repositories/bill/bill_repository.dart';
import '../data/repositories/bill/bill_repository_drift.dart';
import '../data/repositories/budget/budget_repository.dart';
import '../data/repositories/budget/budget_repository_drift.dart';
import '../data/repositories/category/category_repository.dart';
import '../data/repositories/category/category_repository_drift.dart';
import '../data/repositories/detected_payment/detected_payment_repository.dart';
import '../data/repositories/grocery/grocery_repository.dart';
import '../data/repositories/grocery/grocery_repository_drift.dart';
import '../data/repositories/detected_payment/detected_payment_repository_notifications.dart';
import '../data/repositories/receipt/receipt_repository.dart';
import '../data/repositories/receipt/receipt_repository_mlkit.dart';
import '../data/repositories/reminder/reminder_repository.dart';
import '../data/repositories/reminder/reminder_repository_local.dart';
import '../data/repositories/settings/settings_repository.dart';
import '../data/repositories/settings/settings_repository_drift.dart';
import '../data/repositories/sync/sync_repository.dart';
import '../data/repositories/sync/sync_repository_drift.dart';
import '../data/repositories/transaction/transaction_repository.dart';
import '../data/repositories/transaction/transaction_repository_drift.dart';
import '../data/repositories/wallet/wallet_repository.dart';
import '../data/repositories/wallet/wallet_repository_drift.dart';
import '../data/repositories/debt/debt_repository.dart';
import '../data/repositories/permission/permission_repository.dart';
import '../data/repositories/permission/permission_repository_phone.dart';
import '../data/services/local_notification_service.dart';
import '../data/repositories/debt/debt_repository_drift.dart';
import '../data/repositories/wishlist/wishlist_repository.dart';
import '../data/repositories/wishlist/wishlist_repository_drift.dart';
import '../data/services/connectivity_service.dart';
import '../data/services/database/app_database.dart';
import '../data/services/supabase/supabase_config.dart';
import '../data/services/sync/supabase_remote_store.dart';

/// App-level providers. Repositories live here; ViewModels are created in
/// the route builders.
///
/// Everything is saved in the on-device database first (so the app works
/// offline) and synced to Supabase. [config] must be set (see
/// [SupabaseConfig]); `main` shows a setup screen when it is not.
Future<List<SingleChildWidget>> createProviders(SupabaseConfig config) async {
  assert(config.isConfigured, 'Supabase settings are missing');
  final db = AppDatabase();

  await Supabase.initialize(
    url: config.url,
    publishableKey: config.publishableKey,
  );
  final client = Supabase.instance.client;

  final syncRepository = SyncRepositoryDrift(
    db,
    SupabaseRemoteStore(client),
    network: ConnectivityService().networkChanges,
  );

  final auth = AuthRepositorySupabase(
    client.auth,
    db,
    client: client,
    beforeSignOut: () => syncRepository.sync(),
  );
  await auth.load();

  final settings = SettingsRepositoryDrift(db);
  await settings.load();

  // Built after the settings load, so a cold start with the lock on opens
  // locked.
  final appLock = AppLockRepositoryDevice(settings);

  final transactions = TransactionRepositoryDrift(db);
  final bills = BillRepositoryDrift(db);
  // One notification plugin for reminders and the permission check.
  final notifications = LocalNotificationService();
  final reminders = ReminderRepositoryLocal(
    service: notifications,
    settings: settings,
    transactions: transactions,
    bills: bills,
  );

  return [
    Provider<AppDatabase>.value(value: db),
    ChangeNotifierProvider<AuthRepository>.value(value: auth),
    ChangeNotifierProvider<SyncRepository>.value(value: syncRepository),
    ChangeNotifierProvider<SettingsRepository>.value(value: settings),
    ChangeNotifierProvider<AppLockRepository>.value(value: appLock),
    ChangeNotifierProvider<TransactionRepository>.value(value: transactions),
    ChangeNotifierProvider<BillRepository>.value(value: bills),
    ChangeNotifierProvider<GroceryRepository>(
      create: (_) => GroceryRepositoryDrift(db),
    ),
    Provider<ReminderRepository>(
      create: (_) => reminders,
      dispose: (_, r) => r.dispose(),
    ),
    ChangeNotifierProvider<BudgetRepository>(
      create: (_) => BudgetRepositoryDrift(db),
    ),
    ChangeNotifierProvider<CategoryRepository>(
      create: (_) => CategoryRepositoryDrift(db),
    ),
    ChangeNotifierProvider<WalletRepository>(
      create: (_) => WalletRepositoryDrift(db),
    ),
    ChangeNotifierProvider<WishlistRepository>(
      create: (_) => WishlistRepositoryDrift(db),
    ),
    ChangeNotifierProvider<PermissionRepository>(
      create: (_) => PermissionRepositoryPhone(notifications: notifications),
    ),
    ChangeNotifierProvider<DebtRepository>(
      create: (_) => DebtRepositoryDrift(db),
    ),
    // Reads the phone's notifications (Android only).
    ChangeNotifierProvider<DetectedPaymentRepository>(
      create: (_) => DetectedPaymentRepositoryNotifications(db),
    ),
    // Reads receipt photos on the phone (ML Kit, offline).
    Provider<ReceiptRepository>(create: (_) => ReceiptRepositoryMlKit()),
    // Ready for institution APIs (MTN MoMo, Airtel Money, banks). Add a
    // ProviderApiService for each one once API access is granted.
    ChangeNotifierProvider<AccountLinkRepository>(
      create: (_) => AccountLinkRepositoryApi(database: db),
    ),
  ];
}
