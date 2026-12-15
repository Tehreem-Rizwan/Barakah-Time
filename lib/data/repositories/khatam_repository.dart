import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/quran_meta.dart';
import '../../core/utils/quran_marks.dart';

/// Total ayahs in the Quran.
const int kQuranAyahCount = 6236;

/// Where to carry on after reading [surah]:[ayah]: the next ayah, or the
/// start of the next surah when that was the surah's last ayah.
(int, int) resumePosition(int surah, int ayah) {
  final count = kSurahAyahCounts[surah - 1];
  if (ayah < count) return (surah, ayah);
  return (surah < 114 ? surah + 1 : 1, 1);
}

/// One khatam (a read-through of the whole Quran) the user is doing, with
/// its own place: e.g. their regular reading and a Ramadan khatam.
@immutable
class Khatam {
  const Khatam({
    required this.id,
    required this.name,
    this.surah = 1,
    this.ayah = 1,
    this.completed = 0,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final int surah;
  final int ayah;

  /// Times this khatam has been finished.
  final int completed;
  final DateTime updatedAt;

  int get global => QuranMarks.globalAyah(surah, ayah);
  int get juz => QuranMarks.juzOf(global);

  /// Share of the Quran read, 0..1.
  double get progress => global >= kQuranAyahCount ? 1 : (global - 1) / kQuranAyahCount;

  /// Whether the last ayah of the Quran has been reached.
  bool get finished => global >= kQuranAyahCount;

  Khatam copyWith({
    String? name,
    int? surah,
    int? ayah,
    int? completed,
    DateTime? updatedAt,
  }) => Khatam(
    id: id,
    name: name ?? this.name,
    surah: surah ?? this.surah,
    ayah: ayah ?? this.ayah,
    completed: completed ?? this.completed,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'n': name,
    's': surah,
    'a': ayah,
    'c': completed,
    'u': updatedAt.millisecondsSinceEpoch,
  };

  static Khatam? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final name = json['n'];
    final s = json['s'];
    final a = json['a'];
    if (id is! String || name is! String || s is! int || a is! int) {
      return null;
    }
    if (s < 1 || s > 114 || a < 1 || a > kSurahAyahCounts[s - 1]) return null;
    final c = json['c'];
    final u = json['u'];
    return Khatam(
      id: id,
      name: name,
      surah: s,
      ayah: a,
      completed: c is int && c >= 0 ? c : 0,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(u is int ? u : 0),
    );
  }
}

/// The user's khatams, kept on the device.
class KhatamRepository extends ChangeNotifier {
  KhatamRepository(this._prefs, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    _all = _read();
  }

  static const key = 'quran_khatams';
  static const maxCount = 5;
  static const maxNameLength = 40;

  final SharedPreferences _prefs;
  final DateTime Function() _clock;
  late List<Khatam> _all;

  /// Most recently read first.
  List<Khatam> get all =>
      List.unmodifiable([..._all]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)));

  bool get canAdd => _all.length < maxCount;

  Khatam? byId(String id) {
    for (final k in _all) {
      if (k.id == id) return k;
    }
    return null;
  }

  List<Khatam> _read() {
    try {
      final raw = _prefs.getString(key);
      if (raw == null) return [];
      final list = jsonDecode(raw);
      if (list is! List) return [];
      return [
        for (final e in list)
          if (Khatam.fromJson(e) case final k?) k,
      ];
    } catch (_) {
      return [];
    }
  }

  Future<void> _write() async {
    notifyListeners();
    await _prefs.setString(
      key,
      jsonEncode([for (final k in _all) k.toJson()]),
    );
  }

  static String cleanName(String name) {
    final n = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    return n.length > maxNameLength ? n.substring(0, maxNameLength) : n;
  }

  /// Starts a khatam at [surah]:[ayah] (the beginning by default). Null
  /// when [maxCount] khatams already exist or the name is empty.
  Future<Khatam?> add(String name, {int surah = 1, int ayah = 1}) async {
    final n = cleanName(name);
    if (!canAdd || n.isEmpty) return null;
    final now = _clock();
    final k = Khatam(
      id: now.microsecondsSinceEpoch.toRadixString(36),
      name: n,
      surah: surah,
      ayah: ayah,
      updatedAt: now,
    );
    _all = [..._all, k];
    await _write();
    return k;
  }

  Future<void> rename(String id, String name) async {
    final n = cleanName(name);
    if (n.isEmpty) return;
    _all = [for (final k in _all) k.id == id ? k.copyWith(name: n) : k];
    await _write();
  }

  Future<void> remove(String id) async {
    _all = [for (final k in _all) if (k.id != id) k];
    await _write();
  }

  /// Saves the place reached in khatam [id].
  Future<void> moveTo(String id, int surah, int ayah) async {
    final k = byId(id);
    if (k == null || (k.surah == surah && k.ayah == ayah)) return;
    _all = [
      for (final e in _all)
        e.id == id
            ? e.copyWith(surah: surah, ayah: ayah, updatedAt: _clock())
            : e,
    ];
    await _write();
  }

  /// Where "continue" opens khatam [id]. Past the last ayah of the Quran
  /// the khatam is counted as completed and starts again from Al-Fatiha.
  Future<(int, int)?> resume(String id) async {
    final k = byId(id);
    if (k == null) return null;
    if (k.finished) {
      _all = [
        for (final e in _all)
          e.id == id
              ? e.copyWith(
                surah: 1,
                ayah: 1,
                completed: e.completed + 1,
                updatedAt: _clock(),
              )
              : e,
      ];
      await _write();
      return (1, 1);
    }
    return resumePosition(k.surah, k.ayah);
  }
}
