import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../domain/models/receipt_scan.dart';

/// Reads the text on a photo with Google ML Kit, on the phone (no network,
/// nothing leaves the device). Stateless: each call opens a recognizer and
/// closes it afterwards.
class ReceiptTextService {
  const ReceiptTextService();

  /// Every line of text on the image at [imagePath], with its position.
  Future<List<ReceiptLine>> readLines(String imagePath) async {
    final recognizer = TextRecognizer();
    try {
      final text = await recognizer.processImage(
        InputImage.fromFilePath(imagePath),
      );
      return [
        for (final block in text.blocks)
          for (final line in block.lines)
            ReceiptLine(
              text: line.text,
              left: line.boundingBox.left,
              top: line.boundingBox.top,
              right: line.boundingBox.right,
              bottom: line.boundingBox.bottom,
            ),
      ];
    } finally {
      await recognizer.close();
    }
  }
}
