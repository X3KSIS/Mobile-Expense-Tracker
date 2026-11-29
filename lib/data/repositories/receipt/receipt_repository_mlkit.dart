import 'package:flutter/foundation.dart';

import '../../../domain/models/receipt_scan.dart';
import '../../../utils/receipt_parser.dart';
import '../../../utils/result.dart';
import '../../services/receipt_text_service.dart';
import 'receipt_repository.dart';

/// [ReceiptRepository] that reads the photo's text on the phone with
/// ML Kit and picks the details out with [ReceiptParser].
class ReceiptRepositoryMlKit implements ReceiptRepository {
  ReceiptRepositoryMlKit({
    this.service = const ReceiptTextService(),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final ReceiptTextService service;
  final DateTime Function() _clock;

  @override
  Future<Result<ReceiptScan>> scan(String imagePath) async {
    try {
      final lines = await service.readLines(imagePath);
      return Result.ok(ReceiptParser.parse(lines, now: _clock()));
    } on Exception catch (e) {
      debugPrint('Receipt scan failed: $e');
      return Result.error(e);
    }
  }
}
