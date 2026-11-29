import '../../../domain/models/receipt_scan.dart';
import '../../../utils/result.dart';

/// Reads the details of a receipt or invoice from a photo.
///
/// Nothing is stored: the details fill the Add transaction form, and the
/// transaction the user saves is what goes in the database.
abstract class ReceiptRepository {
  /// Reads the receipt in the image at [imagePath]. Returns an empty
  /// [ReceiptScan] when no details could be read, and an error when the
  /// image couldn't be read at all.
  Future<Result<ReceiptScan>> scan(String imagePath);
}
