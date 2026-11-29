import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:movie_watchlist/data/local/account_storage.dart';

void main() {
  test('Legacy data is claimed once; switching accounts preserves isolated copies including case-sensitive UIDs', () async {
    final directory = await Directory.systemTemp.createTemp(
      'watchlist-account-test-',
    );
    Hive.init(directory.path);
    try {
      final guest = await openAccountBoxes(null);
      await guest.$2.put(1, {'review': 'Existing review'});
      final first = await openAccountBoxes('UserA');
      expect(first.$2.get(1)['review'], 'Existing review');
      await first.$2.put(2, {'review': 'First account only'});
      final second = await openAccountBoxes('usera');
      expect(second.$2.values, isEmpty);
      await second.$2.put(3, {'review': 'Second account only'});
      final reopened = await openAccountBoxes('UserA');
      expect(reopened.$2.containsKey(2), isTrue);
      expect(reopened.$2.containsKey(3), isFalse);
      expect(guest.$2.get(1)['review'], 'Existing review');
    } finally {
      await Hive.close();
      // Remove only this test's temporary directory.
      await directory.delete(recursive: true);
    }
  });
}
