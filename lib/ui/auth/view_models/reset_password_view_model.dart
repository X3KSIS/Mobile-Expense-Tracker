import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/auth/auth_repository.dart';
import '../../../utils/command.dart';
import '../../../utils/result.dart';
import 'auth_error_message.dart';

/// What the reset form submits.
typedef ResetInput = ({String code, String password});

/// Sets a new password with the code from the reset email. On success
/// the account is signed in and the router moves to Home.
class ResetPasswordViewModel extends ChangeNotifier {
  ResetPasswordViewModel({
    required this._authRepository,
    required this.email,
    this.resendWait = const Duration(seconds: 60),
  }) {
    reset = Command1<void, ResetInput>(_reset);
    resend = Command0<void>(_resend);
    _startCooldown();
  }

  final AuthRepository _authRepository;

  /// Where the code was sent.
  final String email;

  /// How long to wait before another code can be sent.
  final Duration resendWait;

  late final Command1<void, ResetInput> reset;
  late final Command0<void> resend;

  Timer? _ticker;
  int _secondsLeft = 0;
  bool _disposed = false;

  /// Seconds until [resend] is allowed again; 0 when it is.
  int get secondsUntilResend => _secondsLeft;

  bool get canResend => _secondsLeft == 0 && !resend.running;

  /// Message for the last failed attempt, or null.
  String? get errorMessage => commandErrorMessage(reset);

  void clearError() => reset.clearResult();

  Future<Result<void>> _reset(ResetInput input) async {
    final result = await _authRepository.resetPassword(
      email: email,
      code: input.code,
      newPassword: input.password,
    );
    return switch (result) {
      Ok() => const Result.ok(null),
      Error(:final error) => Result.error(error),
    };
  }

  Future<Result<void>> _resend() async {
    final result = await _authRepository.sendPasswordResetEmail(email);
    if (result is Ok) _startCooldown();
    return result;
  }

  void _startCooldown() {
    _ticker?.cancel();
    _secondsLeft = resendWait.inSeconds;
    if (_secondsLeft == 0) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      _secondsLeft = (_secondsLeft - 1).clamp(0, resendWait.inSeconds);
      if (_secondsLeft == 0) timer.cancel();
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    reset.dispose();
    resend.dispose();
    super.dispose();
  }
}
