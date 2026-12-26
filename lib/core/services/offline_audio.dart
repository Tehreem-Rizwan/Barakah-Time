import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/repositories/quran_repository.dart';
import '../constants/quran_meta.dart';
import '../utils/quran_marks.dart';
import 'audio_cache.dart';

/// Recitations the user chose to download for offline listening (a whole
/// surah, or the whole Quran). Unlike [AudioCache] (recitations saved while
/// they play, trimmed past a size limit) these files stay until the user
/// deletes them.
///
/// Files use [AudioCache.fileNameFor], so the player finds a downloaded ayah
/// from its normal streaming URL (see `AudioService`).
class OfflineAudio extends ChangeNotifier {
  OfflineAudio({
    required SharedPreferences prefs,
    Future<Directory> Function()? baseDir,
    http.Client? client,
    AudioCache? cache,
    this.parallel = 4,
  }) : _prefs = prefs,
       _baseDir = baseDir ?? getApplicationSupportDirectory,
       _client = client ?? http.Client(),
       _cache = cache {
    _done = (_prefs.getStringList(_doneKey) ?? const []).toSet();
  }

  final SharedPreferences _prefs;
  final Future<Directory> Function() _baseDir;
  final http.Client _client;

  /// Recitations already saved while listening; copied instead of
  /// downloaded again.
  final AudioCache? _cache;

  /// Files downloaded at the same time.
  final int parallel;

  static const _doneKey = 'offline_audio_done';
  static const totalSurahs = 114;

  /// Saving needs a file system (not available on web).
  static bool get supported => !kIsWeb;

  /// Finished parts: "12" (recitation of surah 12) and "12:ur" (its Urdu
  /// translation voice).
  late Set<String> _done;

  final List<_Job> _queue = [];
  _Job? _active;
  bool _cancelled = false;

  /// Set when the last download stopped because of an error (usually no
  /// internet). Cleared when a new download starts.
  bool lastFailed = false;

  Future<Directory>? _dir;
  Future<Directory> directory() =>
      _dir ??= () async {
        final dir = Directory('${(await _baseDir()).path}/quran_audio_offline');
        await dir.create(recursive: true);
        return dir;
      }();

  Future<File> fileFor(String url) async =>
      File('${(await directory()).path}/${AudioCache.fileNameFor(url)}');

  /// The downloaded file for [url], or null. Never throws.
  Future<File?> savedFile(String url) async {
    if (!supported) return null;
    try {
      final file = await fileFor(url);
      return await file.exists() ? file : null;
    } catch (_) {
      return null;
    }
  }

  /// URLs of every ayah of [surah]: the recitation, then (when
  /// [translationLang] has a human-voice translation) its translation.
  static List<String> urlsFor(int surah, {String? translationLang}) {
    final count = kSurahAyahCounts[surah - 1];
    final first = QuranMarks.globalAyah(surah, 1);
    final urls = <String>[];
    for (var n = first; n < first + count; n++) {
      urls.add(QuranRepository.arabicAudioUrl(n));
      final tr =
          translationLang == null
              ? null
              : QuranRepository.translationAudioUrl(translationLang, n);
      if (tr != null) urls.add(tr);
    }
    return urls;
  }

  static bool _hasVoice(String? lang) =>
      lang != null && QuranRepository.translationAudioUrl(lang, 1) != null;

  /// Whether [surah] is downloaded, including the [translationLang]
  /// translation voice when that language has one.
  bool isDownloaded(int surah, {String? translationLang}) =>
      _done.contains('$surah') &&
      (!_hasVoice(translationLang) ||
          _done.contains('$surah:$translationLang'));

  /// Surahs whose recitation is downloaded, in order.
  List<int> get downloadedSurahs => [
    for (var s = 1; s <= totalSurahs; s++)
      if (_done.contains('$s')) s,
  ];

  /// Number of surahs whose recitation is downloaded.
  int get downloadedCount => downloadedSurahs.length;

  /// Space used by [surah]'s files (every language), in bytes. Never throws.
  Future<int> surahSizeBytes(int surah) async {
    try {
      final dir = await directory();
      final names = {
        for (final lang in [null, 'ur', 'en', 'fa', 'tr'])
          for (final url in urlsFor(surah, translationLang: lang))
            AudioCache.fileNameFor(url),
      };
      var total = 0;
      for (final name in names) {
        final file = File('${dir.path}/$name');
        if (await file.exists()) total += await file.length();
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  bool get isBusy => _active != null;

  /// True while a whole-Quran download is running or waiting.
  bool get isDownloadingAll => _active?.all == true || _queue.any((j) => j.all);

  /// Surah being downloaded right now, if any.
  int? get currentSurah => _active?.current;

  /// Progress (0..1) of the current surah download.
  double get currentProgress => _active?.surahProgress ?? 0;

  /// Progress (0..1) of the whole current job (e.g. the whole Quran).
  double get jobProgress => _active?.progress ?? 0;

  /// Whether [surah] is downloading or waiting to download.
  bool isPending(int surah) =>
      _active?.pending(surah) == true || _queue.any((j) => j.pending(surah));

  /// Downloads [surah] (recitation and, if available, the translation
  /// voice of [translationLang]). Queued behind a running download.
  Future<void> downloadSurah(int surah, {String? translationLang}) =>
      _enqueue(_Job([surah], translationLang, all: false));

  /// Downloads every surah that isn't downloaded yet.
  Future<void> downloadAll({String? translationLang}) => _enqueue(
    _Job(
      [
        for (var s = 1; s <= totalSurahs; s++)
          if (!isDownloaded(s, translationLang: translationLang)) s,
      ],
      translationLang,
      all: true,
    ),
  );

  Future<void> _enqueue(_Job job) {
    if (job.surahs.isEmpty) return Future.value();
    _queue.add(job);
    lastFailed = false;
    notifyListeners();
    if (_active == null) unawaited(_runQueue());
    return job.done.future;
  }

  /// Stops the running download and clears the queue. Files already
  /// downloaded are kept.
  void cancel() {
    if (_active == null && _queue.isEmpty) return;
    _cancelled = true;
    for (final job in _queue) {
      job.done.complete();
    }
    _queue.clear();
    notifyListeners();
  }

  Future<void> _runQueue() async {
    while (_queue.isNotEmpty) {
      final job = _active = _queue.removeAt(0);
      _cancelled = false;
      notifyListeners();
      try {
        for (final surah in job.surahs) {
          if (_cancelled) break;
          await _downloadSurah(job, surah);
        }
      } catch (e) {
        debugPrint('Offline audio download failed: $e');
        lastFailed = true;
        // Without internet the rest of the queue would fail too.
        for (final waiting in _queue) {
          waiting.done.complete();
        }
        _queue.clear();
      } finally {
        _active = null;
        if (!job.done.isCompleted) job.done.complete();
        notifyListeners();
      }
    }
  }

  Future<void> _downloadSurah(_Job job, int surah) async {
    final lang = _hasVoice(job.lang) ? job.lang : null;
    final urls = urlsFor(surah, translationLang: lang);
    job.start(surah, urls.length);
    notifyListeners();
    var next = 0;
    Future<void> worker() async {
      while (!_cancelled && next < urls.length) {
        final url = urls[next++];
        await _save(url);
        job.fileDone();
        notifyListeners();
      }
    }

    await Future.wait([for (var i = 0; i < parallel; i++) worker()]);
    if (_cancelled) return;
    _done.add('$surah');
    if (lang != null) _done.add('$surah:$lang');
    await _prefs.setStringList(_doneKey, _done.toList());
    job.surahFinished();
    notifyListeners();
  }

  /// Saves one file: already there → nothing; saved while listening →
  /// copy; otherwise download (to a `.part` file first, so a broken
  /// download never looks finished).
  Future<void> _save(String url) async {
    final file = await fileFor(url);
    if (await file.exists()) return;
    final cached = await _cache?.fileFor(url);
    if (cached != null && await cached.exists()) {
      await cached.copy(file.path);
      return;
    }
    final part = File('${file.path}.part');
    Object? error;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final response = await _client
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 60));
        if (response.statusCode != 200) {
          throw HttpException(
            'HTTP ${response.statusCode}',
            uri: Uri.parse(url),
          );
        }
        await part.writeAsBytes(response.bodyBytes, flush: true);
        await part.rename(file.path);
        return;
      } catch (e) {
        error = e;
        if (_cancelled) return;
        await Future<void>.delayed(Duration(milliseconds: 500 * (attempt + 1)));
      }
    }
    throw error!;
  }

  /// Deletes the downloaded files of [surah] (every language).
  Future<void> deleteSurah(int surah) async {
    final names = {
      for (final lang in [null, 'ur', 'en', 'fa', 'tr'])
        for (final url in urlsFor(surah, translationLang: lang))
          AudioCache.fileNameFor(url),
    };
    final dir = await directory();
    for (final name in names) {
      final file = File('${dir.path}/$name');
      if (await file.exists()) await file.delete();
    }
    _done.removeWhere((k) => k == '$surah' || k.startsWith('$surah:'));
    await _prefs.setStringList(_doneKey, _done.toList());
    notifyListeners();
  }

  /// Deletes every download. Cancels a running one first.
  Future<void> deleteAll() async {
    cancel();
    while (_active != null) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    final dir = await directory();
    if (await dir.exists()) await dir.delete(recursive: true);
    _dir = null;
    _done.clear();
    await _prefs.remove(_doneKey);
    notifyListeners();
  }

  /// Space used by downloads, in bytes. Never throws.
  Future<int> sizeBytes() async {
    try {
      final dir = await directory();
      var total = 0;
      await for (final entity in dir.list()) {
        if (entity is File) total += await entity.length();
      }
      return total;
    } catch (_) {
      return 0;
    }
  }
}

class _Job {
  _Job(this.surahs, this.lang, {required this.all});

  final List<int> surahs;
  final String? lang;
  final bool all;
  final done = Completer<void>();

  int? current;
  int _files = 0;
  int _filesDone = 0;
  int _surahsDone = 0;

  void start(int surah, int files) {
    current = surah;
    _files = files;
    _filesDone = 0;
  }

  void fileDone() => _filesDone++;

  void surahFinished() => _surahsDone++;

  double get surahProgress => _files == 0 ? 0 : _filesDone / _files;

  double get progress =>
      surahs.isEmpty ? 0 : (_surahsDone + surahProgress) / surahs.length;

  bool pending(int surah) =>
      surahs.contains(surah) && surahs.indexOf(surah) >= _surahsDone;
}
