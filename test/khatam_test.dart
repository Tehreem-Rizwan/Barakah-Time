import 'package:barakah_time/data/repositories/khatam_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  var now = DateTime(2026, 3, 1, 9);
  KhatamRepository repo() => KhatamRepository(prefs, clock: () => now);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    now = DateTime(2026, 3, 1, 9);
  });

  test('resume position moves past the last ayah of a surah', () {
    expect(resumePosition(2, 10), (2, 10));
    expect(resumePosition(1, 7), (2, 1));
    expect(resumePosition(18, 110), (19, 1));
    expect(resumePosition(114, 6), (1, 1));
  });

  test('each khatam keeps its own place, saved across restarts', () async {
    final r = repo();
    final regular = (await r.add('  Regular  ', surah: 18, ayah: 10))!;
    now = now.add(const Duration(minutes: 1));
    final ramadan = (await r.add('Ramadan khatam'))!;
    expect(regular.name, 'Regular');
    expect(regular.juz, 15);
    expect(ramadan.surah, 1);

    now = now.add(const Duration(minutes: 1));
    await r.moveTo(regular.id, 20, 5);
    final again = repo();
    expect(again.byId(regular.id)!.surah, 20);
    expect(again.byId(regular.id)!.ayah, 5);
    expect(again.byId(ramadan.id)!.surah, 1);
    // Most recently read first.
    expect(again.all.first.id, regular.id);

    await again.rename(ramadan.id, 'Ramzan');
    expect(repo().byId(ramadan.id)!.name, 'Ramzan');
    await again.remove(regular.id);
    expect(repo().all.map((k) => k.id), [ramadan.id]);
  });

  test('at most five, names required', () async {
    final r = repo();
    expect(await r.add('   '), isNull);
    for (var i = 0; i < KhatamRepository.maxCount; i++) {
      now = now.add(const Duration(seconds: 1));
      expect(await r.add('K$i'), isNotNull);
    }
    expect(r.canAdd, isFalse);
    expect(await r.add('one more'), isNull);
  });

  test('finishing the Quran counts a khatam and starts again', () async {
    final r = repo();
    final k = (await r.add('Mine', surah: 114, ayah: 6))!;
    expect(r.byId(k.id)!.finished, isTrue);
    expect(r.byId(k.id)!.progress, 1);
    expect(await r.resume(k.id), (1, 1));
    expect(r.byId(k.id)!.completed, 1);
    expect(r.byId(k.id)!.progress, 0);
    await r.moveTo(k.id, 2, 255);
    expect(await r.resume(k.id), (2, 255));
  });

  test('ignores broken stored data', () async {
    SharedPreferences.setMockInitialValues({
      KhatamRepository.key:
          '[{"id":"a","n":"ok","s":2,"a":3,"u":0},{"id":"b","n":"bad","s":2,"a":999},7]',
    });
    prefs = await SharedPreferences.getInstance();
    expect(repo().all.map((k) => k.id), ['a']);
    SharedPreferences.setMockInitialValues({KhatamRepository.key: 'nope'});
    prefs = await SharedPreferences.getInstance();
    expect(repo().all, isEmpty);
  });
}
