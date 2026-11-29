import '../../../domain/models/receipt_scan.dart';
import '../../../utils/result.dart';
import 'receipt_repository.dart';

/// [ReceiptRepository] for tests: every scan returns [next], or fails
/// when [fail] is set. Remembers the paths it was given.
class ReceiptRepositoryLocalFake implements ReceiptRepository {
  ReceiptRepositoryLocalFake({this.next = const ReceiptScan()});

  ReceiptScan next;
  bool fail = false;
  final List<String> scanned = [];

  @override
  Future<Result<ReceiptScan>> scan(String imagePath) async {
    scanned.add(imagePath);
    if (fail) return Result.error(Exception('Could not read the image'));
    return Result.ok(next);
  }
}
