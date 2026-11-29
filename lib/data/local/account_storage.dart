import 'dart:convert';

import 'package:hive/hive.dart';

Future<(Box<dynamic>, Box<dynamic>, Box<dynamic>)> openAccountBoxes(
  String? uid,
) async {
  // Keep the original boxes intact. Only the first account claims legacy data.
  final ownership = await Hive.openBox<dynamic>('account_ownership_v1');
  final suffix = uid == null
      ? ''
      : '_${utf8.encode(uid).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join()}';
  final watchlist = await Hive.openBox<dynamic>('watchlist_v1$suffix');
  final diary = await Hive.openBox<dynamic>('diary_v1$suffix');
  final profile = await Hive.openBox<dynamic>('profile_v1$suffix');
  if (uid != null && ownership.get('legacyImported') != true) {
    final owner = ownership.get('legacyOwner');
    if (owner == null || owner == uid) {
      await ownership.put('legacyOwner', uid);
      for (final pair in [
        ('watchlist_v1', watchlist),
        ('diary_v1', diary),
        ('profile_v1', profile),
      ]) {
        final legacy = await Hive.openBox<dynamic>(pair.$1);
        for (final key in legacy.keys) {
          if (!pair.$2.containsKey(key)) {
            await pair.$2.put(key, legacy.get(key));
          }
        }
      }
      await ownership.put('legacyImported', true);
    }
  }
  return (watchlist, diary, profile);
}
