 # Progress

Running log of what has been built and what comes next. Newest session first.

## Start here (3 Dec 2026, end of Session 18)

This is where the next session starts.

**Core objective:** expense tracking and spending habits (see `CLAUDE.md`). Judge every feature against it.

### Where we ended

Session 16 worked through the user's list from phone screenshots (custom budgets and icons, Move money from a withdrawal message, the release-build receipt scan fix, a locked savings wallet and a wishlist). Session 17 built the two remaining "next features": **budget rollover** and **several shopping lists**. Session 18 added **debt tracking** (optional, behind the phone's lock). Everything is committed and pushed, and the release APK with all of it is installed on the phone.

**Migrations 1 to 15 are all applied** (3 Dec 2026, checked on the server). Sync works.

**First thing next session:** check on the phone (the release APK is installed): Profile → Phone permissions (allow all three), Scan receipt, Budgets (custom name and icon, rename, delete refused with spending, "Carry over what's left"), a withdrawal message → Move money, Profile → Savings and Wishlist, Shopping list → New list, Preferences → Track debts, then Profile → Debts.

### Where things stand

- **Everything is in a database.** Data is saved on the phone first (Drift, works offline) and synced to Supabase (Postgres with row-level security). Fake repositories exist for tests only.
- **Sign-in:** Supabase Auth with email or username and a password. Email confirmation and password reset use 8-digit emailed codes (no links), sent through Brevo. Optional fingerprint or PIN app lock.
- **Quality:** `flutter analyze` clean, 462 tests pass. Pushed to `origin/main` (GitHub `X3KSIS/Mobile-Expense-Tracker`).
- **Phone:** TECNO KM7 (`1519137578004351`), Android 15.

### What the app does

- **Capture:**
  - Add (Recent shortcuts, "Paste SMS" and "Scan receipt" buttons, Today/Yesterday chips), Edit, Spend again and Undo delete. A title matching a bill due soon offers "Pays your … bill", which moves the bill on when saved.
  - Payments read from notifications, to review and add.
  - Scan receipt: take or pick a photo of a receipt; ML Kit reads it on the phone (offline, Latin script only) and `ReceiptParser` (`lib/utils/`) fills the total, shop, date and category (the one last used at that shop, else a well-known shop's usual one). A note says what it couldn't find. The photo isn't kept.
  - Shopping list: tick items off with prices at the shop; Finish shopping records the trip as one Groceries expense.
  - Default wallet.
- **See spending:**
  - Home: greeting with the preferred name and a connection mark (online/offline, can be turned off); a spending hero (spent this cycle against last, daily bars, safe to spend); Where it went with budget status; habit tip; recent activity; wallets; banners for payments to review and overdue bills.
  - Activity: Spent this week card and spent-per-day headings. History, full-screen search.
  - Reports: one money card, a month picker back to the first month with data, habits, regular payments (with your bills), categories, trend, heatmap. Category trends.
  - Regular payments: your bills plus repeat payments found in the spending, counted once, with what goes out every month.
  - Price tracker: each item's latest price per unit and change, cheapest shop, and how the basket compares with about 3 months ago.
- **Plan:**
  - Budgets per pay cycle: pace marker on each bar, over or under plan, "Spent on budgets" summary, "Not budgeted yet" suggestions.
  - Bills: reminders, overdue list, mark as paid, paid from Add transaction.
  - Wallets: balance and what was spent from each this pay cycle, charges, transfers. Payday. The total card shows what was carried over from last cycle and how it compares with the cycle before (`CarryOver`). Balances are never stored or reset: they run on from the opening balance, so leftovers carry into the next cycle by themselves.
- **Notifications:**
  - Notifications page from the Home bell: budgets, regular payments, bills, payments to review.
  - Phone reminders: a daily "anything to record?" reminder, and bill reminders (a week, 3 days and the day before, then every morning while overdue). Settings for both times.
- **Account:** Profile (tracking stats), personal details (photo, preferred name, username, phone), change password, sync status ("Saved online", "Waiting for connection" or "Couldn't sync"), help sheet, sign out.
- **Preferences:** theme, payday, budget warning level, default wallet, Home options (habits, hide amounts, connection status), hide in recent apps, app lock, track debts.
- **Private money (behind the fingerprint or PIN):** Savings wallet and Wishlist; Debts (when switched on): what you owe and are owed, repayments, due dates and overdue, settle and reopen.
- **Manage:** categories, CSV export.

### Backend (Supabase)

- **Project:** "X3KSIS's Project", ref `ambfmaujbnraqiujckoh`, eu-west-1, free plan. Dashboard: https://supabase.com/dashboard/project/ambfmaujbnraqiujckoh
- **Migrations** (paste a file's *contents* into the SQL Editor, not its path; copying it to the clipboard with `Get-Content -Raw -Encoding UTF8 <file> | Set-Clipboard` is easiest). **1 to 17 applied:**
  1. `20261127000000_init.sql`: tables, RLS, `sync_guard`, new-user seeding.
  2. `20261128000000_preferences.sql`.
  3. `20261128010000_profile_photos.sql` (`avatars` bucket).
  4. `20261128020000_privacy_screen.sql`.
  5. `20261128030000_app_lock.sql`.
  6. `20261129000000_notifications.sql`.
  7. `20261129010000_preferred_name.sql`.
  8. `20261129020000_usernames.sql`.
  9. `20261129030000_bills.sql`: `bills` and `bill_reminder_minutes`.
  10. `20261129040000_connection_status.sql`: `show_connection_status`.
  11. `20261129050000_groceries.sql`: `grocery_items` and `price_records`.
  12. `20261202000000_savings_and_wishlist.sql`: wallet kind `savings` (one per user) and `wish_items`. Applied.
  13. `20261203000000_budget_rollover.sql`: `budgets.rollover_from`. Applied.
  14. `20261203010000_shopping_lists.sql`: `shopping_lists` and `grocery_items.list_id`. Applied.
  15. `20261203020000_debts.sql`: `debts`, `debt_payments` and `profiles.debts_enabled`. Applied.
  16. `20261204000000_fixed_budgets.sql`: `budgets.fixed`. Applied (4 Dec).
  17. `20261204010000_security_advisor_fixes.sql`: pins `sync_guard`'s search_path, stops the API calling `handle_new_user`. Applied (4 Dec, through Claude in Chrome).
- **An unapplied migration breaks all sync** (the app shows "Couldn't sync"). Check a table or column with `curl -H "apikey: <publishable key>" <url>/rest/v1/<table>?select=<col>&limit=1`: PGRST205 or 42703 means missing, 42501 (permission denied) means it exists.
- **Edge Function** `sign-in-with-username` (`supabase/functions/`), deployed with Verify JWT off.
- **New tables need explicit grants** (`grant select, insert, update ... to authenticated`): this project grants nothing by default.
- **Config:** URL and publishable key are built into `SupabaseConfig`. Never put the secret or service_role key in the app.
- **Email:** custom SMTP through Brevo (free plan, 300 a day): login `c5a96b001@smtp-brevo.com`, sender paulmubanga6@gmail.com, Brevo's IP blocking for SMTP keys turned off (Supabase's sending addresses aren't fixed). Templates in `supabase/templates/` (code only). Supabase rate limit 30 emails an hour. If emails fail, read Authentication logs: the `/recover` or `/signup` entry's `error` field ("535 Authentication failed" means the SMTP key in Supabase is wrong). Claude never types the SMTP key; the user pastes it. Setup: `supabase/README.md`, section 3.
- **Device database:** Drift schema version 16.

### How to run and check

- **Build and run from VS Code (F5) or a normal terminal**, not from Claude's shell: its network breaks Gradle downloads. `flutter run -d 1519137578004351`. A new package or Drift change needs a full restart (`R`), not hot reload.
- **dl.google.com serves broken large files on this network** (the ML Kit model came back 11 MB of 18 MB, failing with `bad_record_mac`). `android/build.gradle.kts` lists `https://maven.google.com` before `google()`; keep it.
- **Release builds:** `android/app/proguard-rules.pro` tells R8 to ignore ML Kit's Chinese, Devanagari, Japanese and Korean recognisers (only Latin is bundled).
- **Android build settings in place:** NDK 30.0.16248370; Kotlin in-process, no incremental builds; `FlutterFragmentActivity` (app lock); core library desugaring and the notification receivers.
- **`flutter_local_notifications` is pinned to ^22** (23 needs compileSdk 37, beyond AGP 9.1). Don't upgrade it without moving the Android build to SDK 37.
- **Reading the phone's database:** `adb exec-out run-as com.x3ksis.expensetracker cat app_flutter/expense_tracker.sqlite > phone.sqlite` (`adb` is `%LOCALAPPDATA%\Android\sdk\platform-tools\adb.exe`). Don't take phone screenshots.
- **Checking screens without the phone:** a throwaway golden test in `test/` loads the fonts with `FontLoader('PlusJakartaSans')` from `assets/fonts/`, renders into `build/shots/` with `--update-goldens`, then gets deleted. Icons show as squares there (no icon font); that's expected.
- **Layout tests must load the real font:** the default test font has different metrics and hid a 1px overflow (`test/ui/reports/report_widgets_test.dart` shows how).

### Open issues

1. **Username sign-in rate limit:** Supabase's per-IP sign-in limit sees the Edge Function's address, so it's shared by all username sign-ins. Fine at this scale.
2. **Re-running `flutter_native_splash`** may reset the AppCompat launch themes the app lock needs on Android 8 and below. Check `android/app/src/main/res/values*/styles.xml` afterwards.
3. **Emails from a Gmail sender** may land in spam. Sending from an own domain (verified in Brevo with DKIM and DMARC) would fix it.

### Workflow

- **Commit and push incrementally** (`git push origin main`): every finished step, straight away, in logical commits that each build (user's request, 4 Dec). Never add AI attribution.
- **New packages need approval.** In use: `provider`, `go_router`, `intl`, `notification_listener_service`, `google_mlkit_text_recognition`, `drift`, `drift_flutter`, `supabase_flutter`, `image_picker`, `share_plus`, `local_auth`, `flutter_local_notifications` (^22), `timezone`, `connectivity_plus`, plus dev tools.
- **Rules:** `flutter analyze` at zero, tests with every change, render new screens in light and dark.
- **Data:** every new kind of data needs a Drift table or column (bump `schemaVersion`), a Supabase migration with RLS, grants and the sync guard, an entry in the sync table list, and the user running the migration before testing.
- **ViewModels that reload on repository changes** use the `_reloadAgain` pattern (a change during a load loads once more); `Command.execute` while running returns the run already in flight.
- **Bash heredocs with quotes get mangled** in Claude's shell: write edit scripts to the scratchpad with Write and run them with `python -I`.

### Pick up next

1. **Distribution:** app id `com.x3ksis.expensetracker` and release signing from `android/key.properties` are set up (see `RELEASING.md`); the user creates the key with `keytool` and backs it up. Next: Google Play internal testing (US$25 account) so Play Protect and Samsung Auto Blocker stop blocking installs.
2. **Next features to consider:**
   - **Own email domain** for the code emails (open issue 3).
3. **Later:** direct MoMo and bank APIs wait for the institutions (the seam is ready).
4. **Future improvements:** receipt photos on transactions (Supabase Storage; `image_picker` already in; mind the free plan's 1 GB). The user put this off on 29 Nov.

## Session 18: 3 Dec 2026

- **Debt tracking** (asked for: how much is owed, how much is paid, private and optional). `Debt` (person, direction `iOwe`/`owedToMe`, amount, started, optional due date, note, `closedAt` when settled with money left) and `DebtPayment`, with `DebtStanding` (paid, remaining, overpaid, progress, overdue, settled). Synced tables `debts` and `debt_payments`; setting `debtsEnabled` on the profile (`debts_enabled`), default off.
- Preferences → Privacy → "Track debts" turns it on; Profile → Tracking then lists Debts. The page asks for the fingerprint or PIN on opening and locks again when the app leaves the screen (`LockGateCard`, a shared lock card). Turning it off hides it; the data stays.
- Debts page: navy card (you owe, owed to you, overdue count), "You owe" and "Owed to you" lists (paid of total, what's left, bar, due badge), Settled (expandable). A debt opens a sheet: still to pay, payments (tap to remove), Record a payment (prefilled with what's left), Edit, Settle (with money left: forgiven or written off), Reopen. Debts stay out of spending: repayments aren't expenses.
- Drift schema 15, migration 15. Migrations 12 to 15 applied (a re-runnable combined script; the first paste hadn't taken).
- **Phone permissions** (asked for: make sure the user allows everything the app needs). `PermissionRepository` (`PermissionRepositoryPhone`, rechecks on app resume) covers notification access (payment messages), showing notifications (reminders; POST_NOTIFICATIONS) and no battery restriction (new `expense_tracker/battery` channel in `MainActivity`, REQUEST_IGNORE_BATTERY_OPTIMIZATIONS). Profile → App → Phone permissions lists each with Allowed / Not allowed and Allow; Home shows "Allow N phone permissions" until all are allowed. Camera, photos and fingerprint need no grant. The app reads payment SMS through their notifications; it has no READ_SMS.
- 462 tests, analyze clean. Release APK installed on the phone.
- **Sharing with friends (not the Play Store, for now):** send the APK directly. `flutter build apk --release --split-per-abi` gives `app-arm64-v8a-release.apk` (~37 MB, almost every phone) and `app-armeabi-v7a-release.apk` (~30 MB, old 32-bit phones); `app-release.apk` (~98 MB) holds all three and installs anywhere. `x86_64` is for emulators only. (Until 4 Dec the build was debug-signed as `com.example.flutter_expensetracker`; see Session 19.)

## Session 17: 3 Dec 2026

- **Budget rollover:** "Carry over what's left" on the budget sheet. `Budget.rolloverFrom` (start of the cycle it was switched on in; null = fresh every cycle). `BudgetProgress.carriedInto` walks the monthly cycles since then (at most 24): each starts with the limit plus the carry before it. `BudgetProgress.limit` is the carried limit (never below zero) and is used by Budgets, Home (Where it went) and notifications. The expanded budget card says what was carried. Drift schema 13, migration 13.
- **Several shopping lists:** `ShoppingList` (`domain/models/grocery.dart`), synced `shopping_lists` table; items carry `listId` (null = the main "Shopping list", so existing items stay put). `ListSwitcher` chips under the header (count still to buy, "New list"), `ShoppingListSheet` to name, rename or delete (deleting removes its items; prices stay). Each list has its own basket and Finish shopping. Drift schema 14, migration 14.
- 446 tests, analyze clean.

## Session 16: 2 Dec 2026

- **Budgets:** any name and icon; the budget follows an expense category of that name (created if new). Edit renames the category and changes its icon. Delete is refused while money was spent against it this cycle (`BudgetProblem.inUse`).
- **Icons:** `IconPicker` and `IconField` (`lib/ui/core/ui/`) with a much larger `CategoryIcons` set, used by categories, budgets and the wishlist. Add transaction reloads categories after edits.
- **Messages:** a cash withdrawal opens Move money filled in from the message (`WalletsViewModel.prefillFor`), to any wallet; the message leaves the list once moved.
- **Receipt scan in release builds:** R8 renamed the classes ML Kit loads by name, so every scan failed. Keep rules in `android/app/proguard-rules.pro`.
- **Tray notifications:** the plugin's `getActiveNotifications` throws on a missing `haveExtraPicture`; `NotificationListenerClient.active()` calls the channel directly.
- **Savings and wishlist:** optional savings wallet (`WalletKind.savings`, one per user), set up by the user from Profile and opened only with the device lock (`/savings`). Wishlist (`/wishlist`, `wish_items` table, `WishlistRepository`) with purchases recorded as expenses. Drift schema bumped; migration 12.
- Removed a date-dependent "Coming up" check from the navigation test (it failed early in the month).
- 432 tests, analyze clean.

## Session 15: 29 Nov 2026 (night)

### Done

- **Carry-over question answered:** wallet balances are never stored or reset (opening balance plus everything since), so money left at the end of a cycle carries into the next by itself. Budgets reset each cycle (no rollover; listed under Pick up next).
- **Carried over on Wallets:** the total card ends with "ZMW 1,300.00 carried over from last pay cycle. ZMW 700.00 more than the pay cycle before." ("month" with payday 1; "short at the start" when negative; hidden until something was recorded before this cycle). `CarryOver.compute` (`domain/models/carry_over.dart`): money held across wallets at this payday and at the one before. No database change.
- **Receipt scanning:** Add transaction has "Paste SMS" and "Scan receipt" side by side (`FillButton`, replaces `MessageButton`). Scan opens a sheet (Take a photo / Choose a photo, `receipt_source_sheet.dart`); `image_picker` gives a photo up to 2000px; `ReceiptRepositoryMlKit` reads it with `ReceiptTextService` (ML Kit, Latin script, on the phone, offline) and `ReceiptParser` (`lib/utils/receipt_parser.dart`) picks out:
  - **total:** lines are put back into rows by position (label and amount are separate columns), then the amount beside the strongest label (Grand total / Amount due / Total incl, then Total, then Amount/Due), skipping subtotal, VAT, cash, change, tendered, savings; an amount on the line below its label counts; otherwise the largest unlabelled amount.
  - **shop:** a list of well-known names (Shoprite, Pick n Pay, Spar, Choppies, Hungry Lion, Puma, TotalEnergies, ZESCO…) with their category, else the first header line that isn't an address, phone, TPIN or "tax invoice".
  - **date:** day first; month first only when day first is impossible; written months; future or older than 2 years ignored; time from the same row or anywhere.
  - **category:** the one last used at that shop, else the shop's usual one, else words like pharmacy, restaurant or diesel.
  A note on the form says what was read or what's missing; nothing saves until Save. The photo isn't kept. `ReceiptRepository` is provided at app level with a fake for tests.
- **Android:** `android/app/proguard-rules.pro` keeps R8 from failing on ML Kit's other-language classes (relies on Flutter including that file by default; untested until a release build). Gradle downloads of the ML Kit model failed with `bad_record_mac`: `dl.google.com` serves an 11 MB broken copy of the 18 MB file on this network, while `maven.google.com` serves it whole (checksums verified), so `android/build.gradle.kts` lists `https://maven.google.com` first.
- **Receipt photos** (storing them) moved to Future improvements at the user's request.
- **Tests:** 405 (carry-over, parser on realistic layouts, scan flow in the view model).
- **Not yet confirmed on the phone:** both features and the build fix.

## Session 14: 29 Nov 2026

### Done

- **Sync fix:** sync had been failing since bills because migration 9 wasn't applied, and every failure read "Waiting for connection". `SupabaseRemoteStore` now turns server errors into `RemoteRejectedException`; `SyncStatus.failed` ("Couldn't sync", danger) means the server turned changes down, and the new `SyncStatus.offline` ("Waiting for connection") means no network. The server's message is logged (`Sync failed: ...`).
- **Connection mark on Home:** a `StatusMark` after the name (online: success circle; offline: danger octagon; online but rejected: warning triangle), with tooltip and spoken label, hidden when signed out. `ConnectivityService` (`connectivity_plus`, approved list) feeds `SyncRepositoryDrift(network:)`: losing the network shows offline at once, and getting it back syncs straight away. Preferences → Home → Show connection status (`show_connection_status`, Drift schema 10, migration 10).
- **Reports:** the trend chart measured its value label with a fixed 20px, 1px short in the real font, so a selected tallest month overflowed; it now measures the label (`TextPainter` with the merged default style and text scaler). The money card says "Nothing recorded in Oct" for an empty previous month and "ZMW 0.00 in Oct" when only that figure was zero.
- **Paying a bill from Add transaction:** `BillMatch.find` (`domain/models/bill_match.dart`) matches a new expense to a bill that is overdue or due within 7 days of its date, when a significant word of the bill name (3+ letters, not a filler like "bill") is in the title (spaces and punctuation ignored); most shared words, then soonest due, wins. The Add screen shows "Pays your DStv Compact bill · Due 3 Dec. Next due 3 Jan" with a switch (on by default) under the title; saving moves the bill on and the snackbar says when it is next due. A matched bill also brings its category unless the user picked one (by hand, a Recent shortcut or the opening category). Never offered for income or when editing.
- **Bills on Regular payments:** "Your bills" (soonest due first, tap opens Bills) sits under the total, and their monthly cost counts in "Goes out every month"; spotted sections say "Found in your spending" and spotted bills are "Other bills". Reports' Regular payments shows a "Your bills" line (count, next due, monthly cost) above the spotted ones. `BillMatch.covers`/`withoutBills` (same word rule as linking) keeps a payment the user tracks as a bill from counting twice, now used by Regular payments, Reports, Notifications and the Bills page's "Spotted in your spending" (they compared exact names before).
- **Wallets redesign:** the hero adds "Spent this month/since payday" and "On charges" (Fees & charges from all wallets) under the total; Move money sits under the hero (with a hint when there's only one wallet); each wallet shows its balance, what was spent from it this pay cycle with its share as a bar, and a danger mark below zero ("an income or transfer may be missing"). `WalletSpending.compute` (`domain/models/wallet_spending.dart`); `WalletsViewModel` takes the settings for the payday.
- **Code-based password reset:** "Forgot password?" sends a code and opens `/reset-password` (code, new password, confirm, resend after 60s); `AuthRepository.resetPassword` verifies the recovery code and sets the password, signing in. Email templates with `{{ .Token }}` in `supabase/templates/`; Brevo SMTP steps in `supabase/README.md`. The confirm-email screen no longer mentions a link.
- **Shopping list and price tracker:** `/groceries`: add items (amount and unit optional; the same item again adds to its line), "Buy again" suggestions from earlier prices (added with their last amount), tick off into the basket with an inline price box, Finish shopping (shop with chips from earlier trips, wallet, total from the prices or the receipt) records one Groceries expense with the items in the note, saves each priced item as a `PriceRecord` linked to it, and clears the basket. `/prices`: "Your basket" (latest unit prices vs about 3 months ago over at least 3 items, `PriceTrends.basketChange`), each item with its latest unit price and change. `/prices/item`: latest price, change since the last earlier day, cheapest shop over 90 days, every price (deletable). New synced tables `grocery_items`, `price_records` (Drift schema 11, migration 11), `GroceryRepository` (drift + fake), `domain/models/grocery.dart`, `price_trends.dart`. Linked from Profile → Tracking.
- **Tests:** widget tests that measure layout now load Plus Jakarta Sans (the default test font hid the chart overflow). The sample transactions no longer swap order between midnight and 3 am. 375 tests.
- **Confirmed on the phone:** sync and the connection mark, the chart fix, paying a bill from Add, Mark as paid, a bill reminder at its time, Regular payments with bills, Wallets, password reset by code, the shopping list and price tracker. The force-close check passed (open issue closed).
- **Commits:** `6f97d44`, `6ad2605`, `e6b5eab`, `e298241`, `b3832de`, `8ff6fb6`, `e9be84c`.

## Session 13: 29 Nov 2026

### Done

- **Bills and reminders:** bills the user sets up (name, amount, category, wallet, weekly/monthly/yearly, next due; monthly ones keep their day) in a new synced `bills` table (`BillRepository` drift + fake, `domain/models/bill.dart`). `/bills` lists Overdue first, then Due this week, then Later, with a monthly total; tapping a bill offers Mark as paid (records the expense today and moves the bill to its next date), "Paid, and I already added it", Edit and Delete. "Spotted in your spending" offers detected subscriptions and bills as one-tap bills. Phone reminders (`BillReminders.times`): a week before, 3 days before and on the day, then every morning while overdue, at the bill reminder time (Notification settings, default 08:00, `bill_reminder_minutes`); these replace the old evening-before reminders from detected payments. Entry points: Home overdue banner, Profile → Bills, Notifications page (bill overdue / due in 3 days; detected payments tracked as bills are not shown twice), tapping a reminder. Fixed a reload race in Bills and Home (a change during a load now loads once more).
- **Add transaction:** a visible "Paste a MoMo or bank SMS" bar under the type toggle (replaces the header icon); a Recent row of places recorded at least twice in 90 days (one tap fills title, category and wallet, plus the amount when it never changes; hidden when editing, repeating or filling from a message); When as Today / Yesterday / Other date chips (`DateField` removed). Shared `ChoicePill` in `core/ui`.
- **Profile:** the card shows @username and three tracking stats (day streak, recorded this month, months tracked; `TrackingStats.compute` in `domain/models/tracking_stats.dart`) and opens Personal details when tapped. The menu is regrouped into Account, Tracking and App with shorter subtitles; Help is a real sheet of quick answers (was "coming soon"); About uses the name Expense Tracker; the read-only Currency row moved to the footer ("Amounts in ZMW").
- **Budgets:** the summary is now "Spent on budgets" (it never counted unbudgeted spending) with what is left per day until payday and how many budgets need a look. Each bar has a "today" marker (an even pace through the cycle), cards say how spending compares ("ZMW 870 under plan so far"), show what is left on the right, and the caption uses whole kwacha. A new "Not budgeted yet" section lists the biggest categories without a budget with what went on them this cycle and a one-tap budget at a suggested amount (last cycle's spending, rounded up), which opens the sheet pre-filled.
- **Reports money card:** one card, Spent first and largest, Income and Net in equal columns below, each with its change from the previous month.
- **Sign in with a username:** sign-in takes an email or a username; a username is set in Personal details (unique, 3 to 20 lowercase letters, numbers, dots, underscores) through the `set_username` database function, so a clash is caught at once and never blocks sync (the profile push leaves `username` out; pulls bring it down). Username sign-in goes through the `sign-in-with-username` Edge Function, which looks the account up with the service role and returns only a refresh token (`auth.setSession`), so emails are never exposed and a wrong username fails like a wrong password. Note: Supabase's per-IP sign-in rate limit sees the function's address, not the user's.
- **Month picker:** tap the month on Reports for a sheet with a year switcher and a grid of months, each showing what was spent; reaches back to the first month with data (no longer only 6). The trend chart's 6 months end at the selected month when it is older.

## Session 12: 28 Nov 2026 (late night, continued)

### Done

- **Greeting:** Home says Good morning (5:00 to noon), Good afternoon (to 17:00) or Good evening, with the user's preferred name, or their first name when none is set. "What should we call you?" in Personal details (`preferred_name` on the profile, Drift schema 7, Supabase migration 7, synced).
- **Activity:** a Spent this week card (total, change against the previous 7 days, seven tappable day columns with today picked, money in as a small line) replaces the Money in / Money out tiles; day headings show what was spent (what was received only on days without spending); rows under a day heading show the time, not the date again (also in History and Search).
- **Quality:** `flutter analyze` clean; 299 tests pass; Activity rendered in light and dark.

## Session 11: 28 Nov 2026 (late night)

### Done

- **Home redesigned around spending:** a navy hero with what was spent this pay cycle, the change against the same point last cycle, daily bars (today in coral) and safe to spend with days to payday (tap to change payday); then Where it went (top 4 categories, share of spending, budget status marks), the habit tip, Recent activity, and Wallets last. `CycleSpending.compute` (`domain/models/cycle_spending.dart`).
- **Removed** the net balance card, the separate safe-to-spend card, the navy budget alert (now a status line in Where it went) and the quick actions (the + button covers adding; Receipt and Grocery were placeholders).
- **Also:** `flutter_local_notifications` pinned to 22.x (23 needs compileSdk 37).
- **Quality:** `flutter analyze` clean; 296 tests pass; Home rendered in light and dark.

## Session 10: 28 Nov 2026 (night)

### Done

- **Notifications page** (`/notifications`, from the Home bell): budgets near or over their limit this pay cycle, regular payments due soon or late, and payments to review, grouped New and Earlier; each opens Budgets, Regular payments or Payment messages. Worked out from the data (`SpendingNotifications.compute`, `domain/models/app_notification.dart`); only `notifications_seen_at` is stored. The bell's dot shows only when something is new.
- **Notification settings** (`/notification-settings`, from Profile and the page's header): daily reminder with a time (default 20:00), bill reminders, budget alerts. Profile columns (Drift schema 6, Supabase migration 6), synced.
- **Phone reminders** (`flutter_local_notifications` 23.0.4, `timezone` 0.11.2): `ReminderRepositoryLocal` reschedules on any settings or transaction change: the daily reminder for the next 7 days, skipping today once something was recorded; bills at 18:00 the day before they are due. Tapping one opens Add or Regular payments. Inexact alarms, so no exact-alarm permission. Turning a reminder on asks for notification permission.
- **Android:** core library desugaring, `RECEIVE_BOOT_COMPLETED` with the plugin's receivers, a white wallet `ic_stat_wallet` icon (kept in release by `res/raw/keep.xml`).
- **Quality:** `flutter analyze` clean; 293 tests pass; both pages rendered in light and dark.

## Session 9: 28 Nov 2026 (evening)

### Done

- **App lock** (`local_auth` 3.0.2, approved): Preferences → Privacy → Lock with fingerprint or PIN. Turning it on asks to confirm first. The app locks on a cold start and on coming back after a minute or more away (the gallery or share sheet don't count; neither does the prompt itself). The lock screen covers the app at once, prompts by itself and fades away on unlock. A phone without a screen lock is never shut out. Stored on the profile (`app_lock`, Drift schema 5, Supabase migration 5) and synced. `AppLockRepository` (device + fake), `DeviceAuthService`, `AppLockGate` in `MaterialApp.builder`.
- **Android:** `MainActivity` is a `FlutterFragmentActivity`; `USE_BIOMETRIC` permission; pre-Android 12 launch themes use AppCompat (with `androidx.appcompat` added) so the prompt doesn't crash on Android 8 and below. Re-running `flutter_native_splash` may reset those themes; check them afterwards.
- **Investigated the missing transaction** (open issue 1): narrowed down, not solved.
- **Quality:** `flutter analyze` clean; 274 tests pass; lock screen rendered in light and dark.

## Session 8: 28 Nov 2026

### Done

- **Profile photo** (Personal details, gallery only, `image_picker`): shrunk to 512px, kept in the device database so it shows offline, uploaded to the private `avatars` bucket and downloaded on other devices.
- **Spend again** (Add again for income) on transaction details: the form opens filled in, dated now.
- **Hide in recent apps** (Preferences, Privacy): Android's secure-window flag through a method channel in `MainActivity`. Off by default, applied on start.
- **Demo data fix:** the fake "today" transactions stay on today just after midnight (a test failed between 00:00 and 03:00).
- **Quality:** `flutter analyze` clean; 261 tests pass; new screens rendered and reviewed.

## Session 7: 27 Nov 2026 (into the night)

### Done

- **Running on the phone with Supabase:** project ambfmaujbnraqiujckoh, migration applied and verified. Build fixes: plugins use NDK 30, Kotlin compiles in-process without incremental caches. The project URL and publishable key are built in (`SupabaseConfig`), so F5 connects; no demo sign-in in the app.
- **Email confirmation by code:** Confirm your email screen (`/verify-email`) with resend. Supabase still sends its default link email until custom SMTP is set up (templates are locked without it); the link confirms anyway.
- **Sync loop fixed:** pulls no longer rewrite an unchanged profile (it re-triggered sync every 2 s).
- **Preferences page** (`/preferences`, from Profile): theme, payday, budget warning level, default wallet, show habits on Home, hide amounts on Home (now remembered). New profile columns in Drift (schema 2) and Supabase (`20261128000000_preferences.sql`, applied).

- **Database for everything (offline-first):** a Drift database on the phone (`lib/data/services/database/app_database.dart`) holds transactions, categories, budgets and their order, wallets, transfers, settings (theme, payday), the profile, payments read from notifications and account links. Drift repositories replace the fakes in the app. Writes are marked dirty with a `modifiedAt`; deletes become marks so they sync.
- **Supabase:** migration `supabase/migrations/20261127000000_init.sql` (tables, RLS, `sync_guard` trigger keeping the later edit, new-user seeding of profile, default categories and Cash). `SyncRepositoryDrift` pushes dirty rows and pulls rows stored since the last pull (cursor per table), later edit wins on both sides, retries after failures, runs after changes, every 5 minutes and on resume. Tested with a fake server and two simulated devices.
- **Auth:** `AuthRepositorySupabase` (email and password, email confirmation, password reset email). The device database belongs to the signed-in account; data from before the first sign-in moves to it; sign-out sends unsaved changes and is refused while offline with unsent changes. Form validation restored. Without `--dart-define-from-file=supabase.json` the app shows a setup screen; there is no demo sign-in (the fake auth is for tests only).

- **Category trends:** tapping a category in Reports' Spending by category opens its page (`/category?name=…&month=yyyy-mm`). `CategoryTrends.compute` (domain) gives the last 6 months, what was spent in the selected month against a usual month (the average of earlier months with spending in the category, cut at today's date while the month is still running), where the money went (places grouped by name, how often, average each) and the payments. The page has a navy summary card with the comparison in words, the 6-month column chart (tap a month), Where it went and Payments (tap for details and delete).
- **Provider APIs deferred:** direct MoMo and bank connections wait until the institutions grant API access. The seam is ready: `ProviderApiService` (one per institution, maps records to `MoneyMessage`) and `AccountLinkRepositoryApi` (links a wallet, syncs into payments to review). No institutions wired in, no UI.
- **Backend:** the app is standalone with its own backend (no Django web app). The backend is Supabase; `CLAUDE.md` updated.
- **Edit transactions:** the details sheet has Edit transaction, opening the form (`/add` with the `Transaction` as `extra`) filled with the saved values. Saving calls `TransactionRepository.updateTransaction`, keeping the id, and the original time when the day is unchanged. A category that no longer exists is kept selectable.
- **Quality:** `flutter analyze` clean; 209 tests pass; light and dark renders reviewed.

## Session 5: 26 Nov 2026 (continued)

### Done

- **One icon colour:** category and wallet tiles share `IconTile`: a coral (accentText) outline icon on accentSoft, or white on accentStrong for the selected category in the picker. Stored category colours remain data only.
- **History:** the Activity tab shows the last 7 days (filter, totals and search kept) and ends with a See all activity card. The new History page (`/history`) groups every transaction by month (with each month's money in and out) and day, with the same All / Expenses / Income filter folding rows and months in place.
- **Core objective** added to `CLAUDE.md`: expense tracking and spending habits.
- **Habit insights:** `SpendingInsights.compute` (domain) compares this month so far with the same days last month (whole months for past months): overall pace, biggest category rise and fall, categories rising 3+ months running, top place visited more than once, small spends (ZMW 100 or less) adding up, and the busiest weekday over 90 days. Shown as a Your habits section on Reports (per selected month) and a Your spending habits card on Home with the top insight. Wording lives in `describeInsight` (`insight_row.dart`).
- **Regular payments:** `RecurringPayments.detect` (domain) groups expenses by place and finds weekly, fortnightly and monthly rhythms (3+ payments, 70% of gaps on rhythm, last 200 days). Each gets a usual amount, fixed or varying, a kind (subscription, bill, regular spending), monthly cost, next due date and status (upcoming, due soon within 5 days, late); stopped ones drop out. Reports has a Regular payments section; `/recurring` shows the monthly and yearly total, Coming up, and each kind. Demo data gained a monthly DStv Compact (history only).
- **Quality:** `flutter analyze` clean; 189 tests pass; screens rendered and reviewed.

### Next

1. Category trends over time and personal inflation with the price tracker.
2. Remind before a regular payment is due (needs `flutter_local_notifications`, a planned package).

## Session 4: 26 Nov 2026 (continued)

**Scope:** the three features that set the app apart for Zambian users: wallets, payday-to-payday budgeting and reading mobile money messages. No new packages.

### Done

- **Wallets:** `Wallet` (cash, mobile money, bank) and `Transfer` models; every transaction has a `walletId`. Balances are computed (`WalletBalance.compute`) from opening balance, transactions and transfers. `WalletRepository` with fake Cash, MTN MoMo and Zanaco wallets and monthly top-ups and withdrawals. Wallets page (`/wallets`): money held across wallets, each balance, add or edit a wallet, Move money (with an optional charge saved as a Fees & charges expense), recent transfers. Home has a wallet strip; Add transaction has a Paid from / Received into picker. New Fees & charges category.
- **Payday budgeting:** `PayCycle` (payday to the day before the next; payday 1 = calendar month) and `CycleForecast` (money held spread over the days to payday, the spending pace, the day it runs out, and on track / tight / runs short / empty). Home shows a Safe to spend today card; budgets and the budget alert are measured per pay cycle. Payday is set from the Home card or Profile (`SettingsRepository.payday`, default 1).
- **Mobile money messages:** `MoneyMessageParser` reads MTN MoMo, Airtel Money, Zamtel Kwacha and bank SMS: amount, direction (received, spent, cash withdrawal), provider, other party, charge, balance, reference, date (day first) and a category guess. Add transaction has Fill from a message: paste (or tap Paste), check the preview, fill the form. The matching wallet is picked, and a charge is saved separately unless dropped. Withdrawals point to Move money.
- **Automatic capture (approved package `notification_listener_service`):** Android notification access, explained and requested on a From your messages screen (`/detected`, also from Profile). Payment notifications (parsed, and naming a provider) wait there to be added or dismissed; nothing is saved automatically. Add opens Add transaction pre-filled and clears the item once saved. Home shows a banner while payments wait. Notifications arrive only while the app runs, so the tray is re-scanned on start and every return to the foreground. `android/build.gradle.kts` compiles plugins against SDK 36 (the plugin asked for 34).
- **Quality:** `flutter analyze` clean; 160 tests pass. Screens rendered and reviewed. The APK build could not finish from Claude's sandbox (network downloads failed), so it is not yet verified on the phone.

### Next

1. Run on the phone (`flutter run -d 1519137578004351`), allow notification access, and check real MoMo, Airtel and bank messages are picked up; tune the parser with them (the test samples are made up).
2. Capture while the app is closed would need a background isolate; for now the tray catch-up covers it.
3. Edit or delete wallets that have transactions; show the wallet on transaction details; filter Activity by wallet.
4. Persist settings, wallets and transfers once Drift lands.

## Session 3 — 26 Nov 2026

**Scope:** the UI/UX spec: smooth navigation, status colours with unique icons and shapes, morphing icons with dark mode, skeletons and a slow-motion pull-to-refresh, drag to reorder, card expansion, springy buttons and a focused full-screen search.

### Done

- **Dark mode:** colour, text, gradient and shadow tokens moved into an `AppPalette` theme extension with light and dark palettes; every widget reads `context.colors` / `context.text`. Switching blends every colour over 500 ms. Theme preference (system, light, dark) in a new `SettingsRepository` (in-memory fake). Category icons are lightened on dark surfaces so dark ones (Housing) stay visible.
- **Sun-to-moon toggle** in the Home header: rays swirl and retract, a crescent is cut in, a star twinkles in.
- **Status system:** success, warning, danger and neutral, each with its own colour, shape (circle, triangle, octagon, dashed ring) and glyph. Budgets show On track, Near limit, Over budget or Not started.
- **Budget cards** expand on tap (350 ms ease-out) to show left per day, spent per day and Edit. Long-press to drag them into a new order: the lifted card grows 5% and the others slide aside. Order is saved through `BudgetRepository.reorderBudgets` (budgets are no longer sorted by percentage).
- **Buttons** (primary, header icons, "+", quick actions, search chips) shrink to 95% and spring back.
- **Pull to refresh** on every tab is a slow-motion indicator (`SlowRefresh`): a coral ring fills as you pull, the arrow flips past the trigger, it spins slowly while refreshing and glides back.
- **Full-screen search** (`/search`): the Activity search box glides into a focused page above the tabs, with category suggestions and results by day. Search moved out of the Activity view model.
- **App icon and name:** launcher icons on every platform (Android legacy, adaptive and themed; iOS; macOS; web; Windows) are drawn from one vector copy of the splash wallet. Regenerate with `flutter test tool/app_icon/generate_app_icons_test.dart`. The app is called Expense Tracker everywhere (the in-app wordmark still says ExpenseTrack).
- **Activity filters:** switching All, Expenses and Income folds rows in and out in place instead of swapping the list, and the count and totals roll to their new values. Fixed `FadeSwitcher` throwing tall content about 110px (its drift was 2% of the child's height; now a fixed 8px).
- **Docs:** `CLAUDE.md` has the dark palette, status table and motion rules.
- **Quality:** `flutter analyze` clean; 116 tests pass. Light and dark screens rendered to PNG and reviewed; not yet checked on the phone.

### Next

1. Run on the phone: check dark mode, reorder, pull-to-refresh and search feel.
2. Use the status badges for transactions once they have states (pending, failed, draft), e.g. with recurring payments.
3. Persist the theme preference once Drift lands.
4. Carry-overs from session 2: notifications, receipts, grocery lists, price tracker, reminders, category management.

## Session 2 — 25 Nov 2026

**Scope:** sign-in, sign-up and Profile, then every main feature: Add transaction, Activity, Budgets and Reports. All on fake repositories; no Firebase, database or new packages.

### Done

- **Auth (interface only):** `AuthRepository` (a `ChangeNotifier`) with a local fake. For testing, **any input signs in or signs up**: blank or unknown details open the demo account (Paul Mubanga, demo@expensetrack.app). Form validation on the auth screens is switched off with `TODO(auth)` markers. Nothing is persisted, so the app starts signed out on every launch.
- **Routing:** go_router `redirect` keeps signed-out users on `/login` and `/signup`. The router refreshes only on sign-in/out, not on profile edits (those refreshes raced with popping the edit screen).
- **Sign in / Sign up / Profile / Edit profile:** as designed; Profile opens from the Home avatar and has sign-out with confirmation.
- **Data:** `TransactionCategory` model and `CategoryRepository`; `TransactionRepository` lists, adds and deletes and notifies on change; the fake keeps this month fixed (net 4,820) and adds five earlier months for reports. `Budget` + `BudgetProgress`: spending is computed from transactions, so adding an expense moves the budgets.
- **Add transaction** (`/add`): Expense/Income toggle, big amount input, category grid, optional title, date picker and note. Quick actions open it preset (`/add?type=income`, Grocery preselects Groceries).
- **Activity** tab: all transactions grouped by day with each day's net, search, All/Expenses/Income filter, money in/out totals, and a details sheet with delete (also opened from Home).
- **Budgets** tab: navy month summary, per-budget progress cards (left/over), add/edit/delete via a bottom sheet.
- **Reports** tab: month switcher; income/expenses/net tiles with change vs last month; spending by category (ranked single-hue bars); six-month trend columns with the selected month emphasised; daily spending heatmap on one coral ramp.
- **Fixes:** nav bar overflow on narrow phones, then a follow-up so the active tab's label shows again (the first fix squeezed it out). Domain `Category` renamed to `TransactionCategory` (clashed with Flutter's `Category` annotation).
- **Polish:** smooth nav bar (one eased value drives pill colour, padding, icon colour, and the label sliding open and fading in) and cross-fading tab content. Gradient system per the new rules in `CLAUDE.md`: navy mesh cards, gradient primary button, gradient screen headlines.
- **Motion and loading:** `AppMotion` tokens drive every transition. Pushed screens fade forwards, tabs and content swaps fade through (old out, then new in), the segmented toggle slides, progress bars grow, and toggles, spinners and error banners cross-fade. Loading states show shimmer skeletons shaped like the real content instead of spinners. Sign-in and sign-up content is centred.
- **Quality:** `flutter analyze` clean; 102 tests pass. Screens were rendered to PNG in a throwaway test (real fonts) and reviewed; not yet checked on the phone.

### Next

1. Run on the phone and review all new screens.
2. The user's visual corrections for Home, splash and the nav bar.
3. Notifications screen, receipts, grocery lists, price tracker, reminders, categories management (Profile rows show "coming soon").
4. Later phases: Firebase Auth (restore form validation), Drift storage, Django REST sync. New packages need approval.

## Session 1 — 24 Nov 2026

**Scope:** theme, splash screen, navigation shell and Home screen UI. Mock data only (no backend, Firebase or database).

### Done

- **Setup:** `provider`, `go_router`, `intl`, `flutter_native_splash` (dev). Plus Jakarta Sans (400–800) bundled in `assets/fonts/` with its OFL licence. Folder structure from `CLAUDE.md`; counter demo removed.
- **Theme** (`lib/ui/core/themes/`): colour, spacing, radius and typography tokens; Material 3 `ThemeData` with card, filled/outlined/text button, chip, input, snackbar and tooltip themes.
- **Splash:** native splash (#F7F7F8 with the coral wallet logo, including Android 12). Flutter splash fades and scales in the logo, "ExpenseTrack" wordmark and tagline over 600 ms. `SplashViewModel` waits 1.5 s, then goes to `/home` (auth check is a `TODO(auth)`).
- **Navigation:** `StatefulShellRoute` with Home, Activity, Budgets and Reports. Custom floating pill bottom bar and black "+" button that pushes `/add`. Activity, Budgets, Reports and Add are placeholder screens.
- **Home:** header, balance card with hide-amounts toggle, budget alert card, quick actions and recent activity. `HomeViewModel` loads via a `Command`, exposes loading/error/data state, supports pull-to-refresh.
- **Data:** domain models (`Transaction`, `MonthlySummary`, `BudgetAlert`), abstract repositories and `*_local_fake` implementations with ZMW mock data (net 4,820; Groceries budget 97 % used, ZMW 100 left).
- **Quality:** `flutter analyze` clean; 19 tests pass (HomeViewModel unit tests, Home widget tests, currency formatter, splash → home navigation). Ran on a physical Android 15 device without errors.

### Decisions

- `Transaction.categoryIcon` is a string key and `categoryColor` an ARGB int, so domain models stay free of Flutter types. The UI resolves them in `lib/ui/core/ui/category_icon.dart`.
- `MonthlySummary` has a `month` field for the "Net balance · November" label.
- Fake transactions are dated relative to the current time so "today"/"Yesterday" labels look right.

### Next

1. Review Home, splash and bottom bar on the device and fix any visual issues.
2. Build the next screen: Activity (full transactions list) or Add transaction (`/add`). "See all", "+" and the quick actions already lead there.
3. Notifications screen (bell currently shows "coming soon").
4. Later phases: Firebase Auth (replaces the splash `TODO(auth)` and the hard-coded user name), Drift offline storage, Django REST sync, `fl_chart` reports.

## Session 19: 4 Dec 2026

- **Fixed costs are paid or not paid, never per day** (asked for: rent and subscriptions like Claude, Netflix, Spotify shouldn't be worked out per day). A budget can be marked **"Paid in one go"** (`Budget.fixed`, Drift schema 16, migration 16 `budgets.fixed`). A fixed budget:
  - shows Not paid / Part paid / Paid (`BudgetProgress.paymentStatus`, paid within 5 % so a subscription charged a little under still counts) with a plain bar: no pace marker, no "Left per day" or "Spent per day";
  - has "Mark paid · ZMW …" in its expanded card, which records what is still to pay as an expense today from the default wallet;
  - never carries over, never raises near-limit or over-budget alerts, and reads "paid" / "not paid yet" in Home's Where it went.
- Budgets summary: the per-day figure covers day-to-day budgets only, with "ZMW … of bills still to pay" beneath.
- Home "Safe to spend today" keeps aside what fixed costs still need before payday (`FixedCosts.toPay`: unpaid fixed budgets, plus each time a bill falls due before payday, overdue included, not counting a bill under a fixed budget's category twice), and leaves payments of them out of the daily average (`FixedCosts.isPayment`), so rent day doesn't look like an expensive day. The footer says "After ZMW … of bills still to pay"; "Bills need it all" when they do.
- 474 tests, analyze clean. Migration 16 applied 4 Dec (run from the SQL Editor through Claude in Chrome). Not yet checked on the phone.
- **Data privacy (user's decision: option 1).** No app-level encryption: data is encrypted in transit and at rest on Supabase, but the project owner can read it in the dashboard. The app says so in Profile → Help → "Who can see my data?". Help also explains "Paid in one go" and the new safe-to-spend. Still to do by the user: two-factor sign-in on the Supabase account.
- **Security pass** (asked for: what can improve security). Server side checked: RLS on every table, no service_role key in the app, security definer functions pin `search_path`, `supabase.json` ignored. Android backup turned off (`allowBackup="false"` plus `data_extraction_rules.xml` excluding everything from cloud backup and phone-to-phone transfer), so the on-phone database and session can't be copied off the phone. Still open for the user: Supabase 2FA, server-side password minimum, a permanent release key and real app id.
- **Security Advisor** (4 Dec): 0 errors, 4 warnings. `sync_guard` without a fixed search_path and `handle_new_user` callable by anon and signed-in users are fixed in migration 17 (applied; check returned true, true). Rerun: 0 errors, 1 warning left, "Leaked password protection disabled", which needs the Pro plan. Worth confirming a new sign-up still gets its profile, categories and Cash wallet.
- **Phones flagging the APK as malicious** (Play Protect, Samsung Knox). Causes: notification access (a permission banking malware abuses) on a sideloaded finance app, the debug key and `com.example` id, the battery-exemption permission, and Samsung Auto Blocker, which blocks every non-store app. Done:
  - Battery: `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` removed; Allow opens the phone's battery optimisation list and the page says what to pick.
  - **App id is now `com.x3ksis.expensetracker`** (namespace and Kotlin package too; `ownPackage` in the notification reader matches). Old installs must be uninstalled once; data syncs back.
  - Release signing reads `android/key.properties` (template `android/key.properties.example`; `key.properties` and `*.jks` ignored); without it release builds warn and use the debug key. Creating the key is **put off by the user** (4 Dec); until then release builds are debug-signed under the new id (Gradle warns). When it is created, phones with a debug-signed build need one more uninstall.
  - `RELEASING.md`: app id, key, building, why phones warn, Auto Blocker, Play Protect appeal with SHA-256, Play internal testing as the lasting fix.
- Release APK (debug-signed, `com.x3ksis.expensetracker`) built here and installed on the phone 4 Dec; the old `com.example` app was uninstalled after it showed "Saved online". Phone permissions must be allowed again in the new app.
