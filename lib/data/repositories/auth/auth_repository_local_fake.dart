import 'dart:typed_data';

import '../../../domain/models/app_user.dart';
import '../../../domain/models/auth_exception.dart';
import '../../../utils/result.dart';
import 'auth_repository.dart';

/// In-memory [AuthRepository] for tests only. The app always uses
/// `AuthRepositorySupabase`.
///
/// Every sign-in and sign-up succeeds, whatever is typed:
/// - Signing in with the email of an account created this session opens
///   that account. Any other input (even empty) opens the demo account.
/// - Signing up creates an account from the details given, falling back to
///   the demo name and email for blank fields.
///
/// Nothing is persisted, so the app starts signed out unless [signedIn] is
/// true.
class AuthRepositoryLocalFake extends AuthRepository {
  AuthRepositoryLocalFake({
    this.delay = const Duration(milliseconds: 600),
    bool signedIn = false,
    DateTime? now,
  }) : _now = now ?? DateTime.now() {
    final demo = AppUser(
      id: 'user-1',
      name: demoName,
      email: demoEmail,
      phone: '0971234567',
      createdAt: DateTime(_now.year, _now.month - 3, 12),
    );
    _accounts[demoEmail] = demo;
    if (signedIn) _currentUser = demo;
  }

  static const String demoName = 'Paul Mubanga';
  static const String demoEmail = 'demo@expensetrack.app';

  /// Simulated network latency.
  final Duration delay;

  final DateTime _now;
  final Map<String, AppUser> _accounts = {};
  AppUser? _currentUser;
  int _nextId = 2;

  @override
  bool get isAuthenticated => _currentUser != null;

  @override
  AppUser? get currentUser => _currentUser;

  @override
  Future<Result<AppUser>> signIn({
    required String identifier,
    required String password,
  }) async {
    await Future<void>.delayed(delay);
    final name = identifier.trim().toLowerCase();
    final byUsername = identifier.contains('@')
        ? null
        : _accounts.values.where((a) => a.username == name).firstOrNull;
    final user =
        byUsername ??
        _accounts[_normalise(identifier)] ??
        _accounts[demoEmail]!;
    _setUser(user);
    return Result.ok(user);
  }

  @override
  Future<Result<AppUser>> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(delay);
    final trimmedName = name.trim();
    final key = _normalise(email).isEmpty ? demoEmail : _normalise(email);
    final user = AppUser(
      id: 'user-${_nextId++}',
      name: trimmedName.isEmpty ? demoName : trimmedName,
      email: key,
      createdAt: _now,
    );
    _accounts[key] = user;
    _setUser(user);
    return Result.ok(user);
  }

  /// The password [changePassword] treats as current; anything else is
  /// wrong.
  String currentPassword = 'kwacha2026';

  @override
  Future<Result<void>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await Future<void>.delayed(delay);
    if (_currentUser == null) {
      return const Result.error(AuthException(AuthErrorCode.notSignedIn));
    }
    if (currentPassword != this.currentPassword) {
      return const Result.error(AuthException(AuthErrorCode.wrongPassword));
    }
    if (newPassword == currentPassword) {
      return const Result.error(AuthException(AuthErrorCode.samePassword));
    }
    this.currentPassword = newPassword;
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> confirmPassword(String password) async {
    await Future<void>.delayed(delay);
    if (_currentUser == null) {
      return const Result.error(AuthException(AuthErrorCode.notSignedIn));
    }
    if (password != currentPassword) {
      return const Result.error(AuthException(AuthErrorCode.wrongPassword));
    }
    return const Result.ok(null);
  }

  /// Whether [deleteAccount] has deleted the account.
  bool accountDeleted = false;

  @override
  Future<Result<void>> deleteAccount({required String password}) async {
    final confirmed = await confirmPassword(password);
    if (confirmed is Error<void>) return confirmed;
    accountDeleted = true;
    _setUser(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<AppUser>> setPhoto(Uint8List? photo) async {
    await Future<void>.delayed(delay);
    final user = _currentUser;
    if (user == null) {
      return const Result.error(AuthException(AuthErrorCode.notSignedIn));
    }
    final updated = AppUser(
      id: user.id,
      name: user.name,
      email: user.email,
      phone: user.phone,
      createdAt: user.createdAt,
      photo: photo,
      preferredName: user.preferredName,
      username: user.username,
    );
    _currentUser = updated;
    _accounts[user.email] = updated;
    notifyListeners();
    return Result.ok(updated);
  }

  @override
  Future<Result<AppUser>> setUsername(String? username) async {
    await Future<void>.delayed(delay);
    final user = _currentUser;
    if (user == null) {
      return const Result.error(AuthException(AuthErrorCode.notSignedIn));
    }
    final name = username?.trim().toLowerCase() ?? '';
    if (name.isNotEmpty && !RegExp(r'^[a-z0-9_.]{3,20}$').hasMatch(name)) {
      return const Result.error(AuthException(AuthErrorCode.usernameInvalid));
    }
    final taken = _accounts.values.any(
      (a) => a.id != user.id && a.username == name,
    );
    if (name.isNotEmpty && taken) {
      return const Result.error(AuthException(AuthErrorCode.usernameTaken));
    }
    final updated = user.copyWith(
      username: name.isEmpty ? null : name,
      clearUsername: name.isEmpty,
    );
    _accounts[user.email] = updated;
    _setUser(updated);
    return Result.ok(updated);
  }

  @override
  Future<Result<bool>> isUsernameAvailable(String username) async {
    final name = username.trim().toLowerCase();
    final me = _currentUser?.id;
    return Result.ok(
      !_accounts.values.any((a) => a.id != me && a.username == name),
    );
  }

  /// The only code [verifyEmail] accepts.
  static const String validCode = '123456';

  @override
  Future<Result<AppUser>> verifyEmail({
    required String email,
    required String code,
  }) async {
    await Future<void>.delayed(delay);
    final account = _accounts[_normalise(email)];
    if (code.trim() != validCode || account == null) {
      return const Result.error(AuthException(AuthErrorCode.invalidCode));
    }
    _currentUser = account;
    notifyListeners();
    return Result.ok(account);
  }

  @override
  Future<Result<void>> resendEmailCode(String email) async {
    await Future<void>.delayed(delay);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> signOut() async {
    await Future<void>.delayed(delay);
    _setUser(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> sendPasswordResetEmail(String email) async {
    await Future<void>.delayed(delay);
    return const Result.ok(null);
  }

  /// Accepts [validCode] for a known account and sets the password.
  @override
  Future<Result<AppUser>> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await Future<void>.delayed(delay);
    final account = _accounts[_normalise(email)];
    if (code.trim() != validCode || account == null) {
      return const Result.error(AuthException(AuthErrorCode.invalidCode));
    }
    currentPassword = newPassword;
    _setUser(account);
    return Result.ok(account);
  }

  @override
  Future<Result<AppUser>> updateProfile({
    required String name,
    required String phone,
    String preferredName = '',
  }) async {
    await Future<void>.delayed(delay);
    final user = _currentUser;
    if (user == null) {
      return const Result.error(AuthException(AuthErrorCode.notSignedIn));
    }
    final trimmedPhone = phone.trim();
    final preferred = preferredName.trim();
    final updated = user.copyWith(
      name: name.trim(),
      phone: trimmedPhone.isEmpty ? null : trimmedPhone,
      clearPhone: trimmedPhone.isEmpty,
      preferredName: preferred.isEmpty ? null : preferred,
      clearPreferredName: preferred.isEmpty,
    );
    _accounts[user.email] = updated;
    _setUser(updated);
    return Result.ok(updated);
  }

  void _setUser(AppUser? user) {
    _currentUser = user;
    notifyListeners();
  }

  static String _normalise(String email) => email.trim().toLowerCase();
}
