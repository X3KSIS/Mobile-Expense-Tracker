import 'package:flutter_expensetracker/data/services/notification_listener_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NotificationListenerClient.fromChannelMap', () {
    test('reads a tray notification as Android sends it', () {
      final posted = DateTime(2026, 12, 2, 19, 29);
      final n = NotificationListenerClient.fromChannelMap({
        'id': 7,
        'packageName': 'com.android.messaging',
        'title': 'FNB',
        'content': 'Cash withdrawal of ZMW 1,000.00',
        'onGoing': false,
        'postTime': posted.millisecondsSinceEpoch,
      });

      expect(n.packageName, 'com.android.messaging');
      expect(n.title, 'FNB');
      expect(n.content, 'Cash withdrawal of ZMW 1,000.00');
      expect(n.postedAt, posted);
      expect(n.removed, isFalse);
    });

    test('copes with missing values instead of throwing', () {
      // The plugin's own parser throws here: there is no haveExtraPicture.
      final before = DateTime.now();
      final n = NotificationListenerClient.fromChannelMap({
        'packageName': 'com.mtn.momo',
        'title': null,
        'content': null,
      });

      expect(n.title, '');
      expect(n.content, '');
      expect(n.postedAt.isBefore(before), isFalse);
    });
  });
}
