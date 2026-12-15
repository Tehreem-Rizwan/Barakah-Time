import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'app_init_status.dart';

/// One person's reading over the last 7 days.
@immutable
class LeaderboardEntry {
  const LeaderboardEntry({
    required this.uid,
    required this.name,
    this.seconds = 0,
    this.ayahs = 0,
    this.hasanat = 0,
    this.isMe = false,
  });

  final String uid;
  final String name;
  final int seconds;
  final int ayahs;
  final int hasanat;
  final bool isMe;

  /// Ranked by time read, then hasanat.
  static int compare(LeaderboardEntry a, LeaderboardEntry b) {
    final t = b.seconds.compareTo(a.seconds);
    return t != 0 ? t : b.hasanat.compareTo(a.hasanat);
  }
}

enum AddFriendResult { added, notFound, yourOwnCode, failed }

/// Family & friends leaderboard (Firestore). Only people who exchanged an
/// invite code can see each other's weekly reading; see firestore.rules.
///
/// - `leaderboard/{uid}`: name, invite code and this week's totals.
/// - `leaderboard/{uid}/friends/{friendUid}`: who may read it.
/// - `inviteCodes/{code}`: which user a code belongs to.
abstract class Leaderboard {
  Future<String?> myCode(String uid);
  Future<void> publish(
    String uid, {
    required String name,
    required DateTime now,
    required int seconds,
    required int ayahs,
    required int hasanat,
  });
  Future<AddFriendResult> addFriend(String uid, String code);
  Future<void> removeFriend(String uid, String friendUid);

  /// The user and their friends, unsorted (null when offline/failed).
  Future<List<LeaderboardEntry>?> entries(String uid, {required DateTime now});
}

class FirestoreLeaderboard implements Leaderboard {
  /// Letters and digits that can't be mistaken for each other.
  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const codeLength = 6;

  bool get _available => AppInitStatus.firebaseReady;
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _me(String uid) =>
      _db.collection('leaderboard').doc(uid);

  static String normalizeCode(String code) =>
      code.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

  static String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  @override
  Future<String?> myCode(String uid) async {
    if (!_available) return null;
    try {
      final doc = await _me(uid).get();
      final existing = doc.data()?['code'];
      if (existing is String && existing.length == codeLength) return existing;
      final random = Random.secure();
      for (var attempt = 0; attempt < 5; attempt++) {
        final code = String.fromCharCodes([
          for (var i = 0; i < codeLength; i++)
            _alphabet.codeUnitAt(random.nextInt(_alphabet.length)),
        ]);
        final ref = _db.collection('inviteCodes').doc(code);
        if ((await ref.get()).exists) continue;
        await ref.set({'uid': uid});
        await _me(uid).set({'code': code}, SetOptions(merge: true));
        return code;
      }
    } catch (e) {
      debugPrint('Leaderboard code failed: $e');
    }
    return null;
  }

  @override
  Future<void> publish(
    String uid, {
    required String name,
    required DateTime now,
    required int seconds,
    required int ayahs,
    required int hasanat,
  }) async {
    if (!_available) return;
    try {
      await _me(uid).set({
        'name': name.length > 40 ? name.substring(0, 40) : name,
        'day': _dayKey(now),
        'seconds': seconds,
        'ayahs': ayahs,
        'hasanat': hasanat,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Leaderboard publish failed: $e');
    }
  }

  @override
  Future<AddFriendResult> addFriend(String uid, String code) async {
    if (!_available) return AddFriendResult.failed;
    final c = normalizeCode(code);
    if (c.length != codeLength) return AddFriendResult.notFound;
    try {
      final owner = (await _db.collection('inviteCodes').doc(c).get())
          .data()?['uid'];
      if (owner is! String) return AddFriendResult.notFound;
      if (owner == uid) return AddFriendResult.yourOwnCode;
      final batch =
          _db.batch()
            ..set(_me(uid).collection('friends').doc(owner), {
              'addedAt': FieldValue.serverTimestamp(),
            })
            // Allowed by the rules only with the friend's own code.
            ..set(_me(owner).collection('friends').doc(uid), {
              'code': c,
              'addedAt': FieldValue.serverTimestamp(),
            });
      await batch.commit();
      return AddFriendResult.added;
    } catch (e) {
      debugPrint('Adding friend failed: $e');
      return AddFriendResult.failed;
    }
  }

  @override
  Future<void> removeFriend(String uid, String friendUid) async {
    if (!_available) return;
    try {
      final batch =
          _db.batch()
            ..delete(_me(uid).collection('friends').doc(friendUid))
            ..delete(_me(friendUid).collection('friends').doc(uid));
      await batch.commit();
    } catch (e) {
      debugPrint('Removing friend failed: $e');
    }
  }

  /// On account deletion: unlinks every friend, then removes the user's
  /// entry. Invite codes stay reserved (they point to a deleted uid).
  static Future<void> deleteAllFor(FirebaseFirestore db, String uid) async {
    final me = db.collection('leaderboard').doc(uid);
    final friends = await me.collection('friends').get();
    for (final d in friends.docs) {
      final theirs = db
          .collection('leaderboard')
          .doc(d.id)
          .collection('friends')
          .doc(uid);
      try {
        final batch = db.batch()
          ..delete(d.reference)
          ..delete(theirs);
        await batch.commit();
      } catch (_) {
        await d.reference.delete();
      }
    }
    await me.delete();
  }

  @override
  Future<List<LeaderboardEntry>?> entries(
    String uid, {
    required DateTime now,
  }) async {
    if (!_available) return null;
    try {
      final friends = await _me(uid).collection('friends').get();
      final ids = [uid, ...friends.docs.map((d) => d.id)];
      final docs = await Future.wait(
        ids.map(
          (id) => _me(id).get().then<DocumentSnapshot<Map<String, dynamic>>?>(
            (d) => d,
            // A friend who removed us can no longer be read.
            onError: (_) => null,
          ),
        ),
      );
      final oldest = _dayKey(now.subtract(const Duration(days: 6)));
      return [
        for (final d in docs)
          if (d != null && (d.exists || d.id == uid))
            _entry(d.id, d.data() ?? const {}, uid, oldest),
      ];
    } catch (e) {
      debugPrint('Leaderboard load failed: $e');
      return null;
    }
  }

  static LeaderboardEntry _entry(
    String id,
    Map<String, dynamic> data,
    String me,
    String oldestDay,
  ) {
    // Totals not updated within the week are out of date: show zero.
    final day = data['day'];
    final current = day is String && day.compareTo(oldestDay) >= 0;
    int n(String key) => current ? (data[key] as num?)?.toInt() ?? 0 : 0;
    return LeaderboardEntry(
      uid: id,
      name: (data['name'] as String?) ?? '',
      seconds: n('seconds'),
      ayahs: n('ayahs'),
      hasanat: n('hasanat'),
      isMe: id == me,
    );
  }
}
