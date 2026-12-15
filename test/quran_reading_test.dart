import 'package:barakah_time/data/repositories/quran_reading_repository.dart';
import 'package:barakah_time/presentation/quran_reading_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  // Ayah n has 10 * n letters.
  QuranReadingRepository repo() => QuranReadingRepository(
    prefs,
    texts: () async => [for (var i = 1; i <= 20; i++) 'ب' * (10 * i)],
  );

  test('counts letters, not harakat or spaces', () {
    expect(QuranReadingRepository.countLetters('بِسْمِ ٱللَّهِ'), 7);
  });

  test('records time, ayahs once a day, and hasanat', () async {
    final r = repo();
    final day = DateTime(2026, 12, 15, 10);
    await r.record(now: day, seconds: 90, ayahs: [1, 2]);
    await r.record(now: day, seconds: 30, ayahs: [2, 3]);
    final d = r.dayOf(day);
    expect(d.seconds, 120);
    expect(d.ayahs, {1, 2, 3});
    expect(d.hasanat, (10 + 20 + 30) * 10);
    expect(r.totalHasanat, 600);
    expect(r.totalAyahs, 3);

    // The next day the same ayahs count again; it survives a restart.
    await r.record(now: day.add(const Duration(days: 1)), ayahs: [1]);
    final again = repo();
    expect(again.totalAyahs, 4);
    expect(again.dayOf(day).ayahs, {1, 2, 3});
  });

  test('streak: goal days in a row; today not done yet keeps it', () async {
    final r = repo();
    await r.setGoal(5);
    final today = DateTime(2026, 12, 15, 20);
    Future<void> read(int daysAgo, int minutes) => r.record(
      now: DateTime(2026, 12, 15 - daysAgo, 9),
      seconds: minutes * 60,
    );
    await read(1, 5);
    await read(2, 6);
    await read(3, 2); // missed the goal
    await read(4, 10);
    expect(r.streak(today), 2);
    await read(0, 5);
    expect(r.streak(today), 3);
    expect(r.bestStreak(), 3);
    expect(r.week(today).map((d) => d.metGoal(5)).toList(), [
      false, false, true, false, true, true, true, //
    ]);
    // A lower goal turns the 2-minute day into a goal day too.
    await r.setGoal(2);
    expect(r.streak(today), 5);
    expect(r.weekTotals(today).seconds, 28 * 60);
  });

  test('session: time only while active; ayahs once read', () async {
    final r = repo();
    await r.ensureLetters();
    var now = DateTime(2026, 12, 15, 9);
    var visible = <int>[1, 2]; // 10 + 20 letters: 30 / 25 = 1.2 s
    int? playing;
    final s = QuranReadingSession(
      r,
      visibleAyahs: () => visible,
      playingAyah: () => playing,
      clock: () => now,
    );
    s.interaction();
    void tick() {
      now = now.add(QuranReadingSession.tick);
      s.onTick();
    }

    tick();
    await s.flush();
    expect(r.dayOf(now).ayahs, isEmpty); // not long enough yet
    tick();
    await s.flush();
    expect(r.dayOf(now).ayahs, {1, 2});
    expect(r.dayOf(now).seconds, 2);

    // Idle: the screen was left open, nothing counts.
    now = now.add(QuranReadingSession.idleAfter);
    visible = [20]; // 200 letters
    for (var i = 0; i < 20; i++) {
      tick();
    }
    await s.flush();
    expect(r.dayOf(now).seconds, 2);
    expect(r.dayOf(now).ayahs, {1, 2});

    // Listening counts, and the recited ayah is read.
    playing = 7;
    tick();
    await s.flush();
    expect(r.dayOf(now).seconds, 3);
    expect(r.dayOf(now).ayahs, contains(7));
  });
}
