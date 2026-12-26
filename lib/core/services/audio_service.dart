import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:just_audio/just_audio.dart';

import 'audio_cache.dart';
import 'offline_audio.dart';

/// Snapshot of what the app is currently playing.
///
/// UI should derive play/pause icons from this (via [AudioService.statusStream]
/// or [AudioService.status]) instead of comparing `currentMediaId` alone,
/// so icons stay correct for both recorded audio and text-to-speech and reset
/// when playback finishes.
@immutable
class AudioStatus {
  final String? mediaId;
  final String? title;
  final String? artist;

  /// True while sound is actually being produced.
  final bool isPlaying;

  /// True when playback of [mediaId] is paused and can be resumed.
  final bool isPaused;

  /// True when the current media is text-to-speech (no seek bar).
  final bool isTts;

  const AudioStatus({
    this.mediaId,
    this.title,
    this.artist,
    this.isPlaying = false,
    this.isPaused = false,
    this.isTts = false,
  });

  static const idle = AudioStatus();

  bool get isActive => mediaId != null && (isPlaying || isPaused);

  /// Whether [id] is the item currently producing sound.
  bool isPlayingMedia(String? id) => id != null && mediaId == id && isPlaying;

  @override
  bool operator ==(Object other) =>
      other is AudioStatus &&
      other.mediaId == mediaId &&
      other.title == title &&
      other.artist == artist &&
      other.isPlaying == isPlaying &&
      other.isPaused == isPaused &&
      other.isTts == isTts;

  @override
  int get hashCode =>
      Object.hash(mediaId, title, artist, isPlaying, isPaused, isTts);
}

class AudioService {
  final AudioPlayer _player = AudioPlayer();

  /// Saves recitations while they stream so they replay offline.
  final AudioCache? _cache;

  /// Surahs the user downloaded for offline listening (played first).
  final OfflineAudio? _downloads;

  /// Whether every item of the current playlist is on the phone; decides
  /// which error to show when playback fails.
  bool _allLocal = false;
  final FlutterTts _tts = FlutterTts();

  final StreamController<AudioStatus> _statusController =
      StreamController<AudioStatus>.broadcast();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();

  AudioStatus _status = AudioStatus.idle;

  /// Remaining TTS segments (e.g. Arabic then translation) and the one
  /// currently being spoken, so TTS can be paused and resumed.
  final List<_TtsSegment> _ttsQueue = [];
  _TtsSegment? _currentSegment;

  /// Increments on every new playback request so stale async callbacks
  /// (e.g. a TTS completion from a previous item) are ignored.
  int _session = 0;

  /// Repetitions of the current playlist (see [playList]); 0 = forever.
  int _repeatTotal = 1;
  int _repeatPass = 1;
  final StreamController<int> _repeatController =
      StreamController<int>.broadcast();

  AudioService({
    AudioCache? cache,
    bool saveForOffline = true,
    OfflineAudio? downloads,
  }) : _cache =
           saveForOffline && AudioCache.supported
               ? (cache ?? AudioCache())
               : null,
       _downloads = downloads {
    unawaited(_cache?.trim());
    _configureSession();
    _initTts();
    _player.playerStateStream.listen(_onPlayerState);
    // just_audio 0.10 reports mid-playback failures (e.g. network lost)
    // only here; without this the bar stalls silently.
    _player.errorStream.listen((e) {
      debugPrint('Audio playback error: ${e.code} ${e.message}');
      _errorController.add(_playErrorKey);
      stop();
    });
  }

  /// Declares the app as a long-form audio player (Quran recitation): plays
  /// with the silent switch on and, with `UIBackgroundModes: audio` in
  /// Info.plist, continues when the screen locks. Pauses when headphones
  /// are unplugged.
  Future<void> _configureSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      session.becomingNoisyEventStream.listen((_) {
        pause();
      });
    } catch (e) {
      debugPrint('Audio session configuration failed: $e');
    }
  }

  Future<void> _initTts() async {
    try {
      await _tts.setSpeechRate(0.5);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(false);
    } catch (e) {
      debugPrint('TTS init failed: $e');
    }
    _tts.setCompletionHandler(_onTtsSegmentDone);
    _tts.setCancelHandler(() {});
    _tts.setErrorHandler((msg) {
      _errorController.add('audio_error_speech');
      _setStatus(AudioStatus.idle);
    });
  }

  // ---------------------------------------------------------------------------
  // Public state
  // ---------------------------------------------------------------------------

  AudioPlayer get player => _player;

  AudioStatus get status => _status;

  /// Emits the current status immediately, then every change.
  Stream<AudioStatus> get statusStream async* {
    yield _status;
    yield* _statusController.stream;
  }

  /// Error l10n keys ('audio_error_play', 'audio_error_speech'); translate
  /// with `l10n.translate(key)` before showing.
  Stream<String> get errorStream => _errorController.stream;

  String? get currentMediaId => _status.mediaId;
  String? get currentTitle => _status.title;
  String? get currentArtist => _status.artist;

  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<Duration> get positionStream => _player.positionStream;

  /// Playback speed for recorded audio (recitation and translation). The
  /// pitch is kept, so the reciter's voice sounds natural. Text-to-speech
  /// has its own rate and is not affected.
  double get speed => _player.speed;

  Future<void> setSpeed(double speed) async {
    try {
      await _player.setSpeed(speed);
    } catch (e) {
      debugPrint('Setting playback speed failed: $e');
    }
  }

  /// Index of the playlist item playing (see [playList]), or null.
  Stream<int?> get currentIndexStream => _player.currentIndexStream;
  int? get currentIndex => _player.currentIndex;

  /// Which repetition of the playlist is playing (1-based), and how many
  /// were asked for (0 = forever). See [playList]'s `repeat`.
  int get repeatPass => _repeatPass;
  int get repeatTotal => _repeatTotal;
  Stream<int> get repeatPassStream => _repeatController.stream;

  /// Kept for backwards compatibility: emits whether *anything* is playing.
  Stream<bool> get isPlayingStream =>
      statusStream.map((s) => s.isPlaying).distinct();

  bool isCurrentlyPlaying(String? mediaId) => _status.isPlayingMedia(mediaId);

  // ---------------------------------------------------------------------------
  // Recorded audio
  // ---------------------------------------------------------------------------

  /// Plays a single URL. Tapping the same [mediaId] again toggles pause/resume.
  Future<void> playUrl(
    String url, {
    String? title,
    String? artist,
    String? mediaId,
  }) {
    return _playSources(
      [url],
      title: title ?? 'Quran Recitation',
      artist: artist ?? 'Mishary Rashid Alafasy',
      mediaId: mediaId ?? url,
    );
  }

  /// Plays a list of URLs back to back. Same toggle behaviour as [playUrl].
  /// [repeat] plays the whole list that many times (0 = until stopped),
  /// e.g. for memorising.
  Future<void> playList(
    List<String> urls, {
    String? title,
    String? artist,
    String? mediaId,
    int repeat = 1,
  }) {
    return _playSources(
      urls,
      title: title ?? 'Surah Recitation',
      artist: artist ?? 'Mishary Rashid Alafasy',
      mediaId: mediaId ?? urls.join('|'),
      repeat: repeat,
    );
  }

  Future<void> _playSources(
    List<String> urls, {
    required String title,
    required String artist,
    required String mediaId,
    int repeat = 1,
  }) async {
    if (urls.isEmpty) return;

    // Toggle behaviour for the same item.
    if (_status.mediaId == mediaId && !_status.isTts) {
      if (_status.isPlaying) {
        await pause();
        return;
      }
      if (_status.isPaused) {
        await resume();
        return;
      }
    }

    final session = ++_session;
    await _stopTts();
    _repeatTotal = repeat < 0 ? 1 : repeat;
    _setRepeatPass(1);
    _setStatus(
      AudioStatus(
        mediaId: mediaId,
        title: title,
        artist: artist,
        isPlaying: true,
      ),
    );

    try {
      final sources = await Future.wait(urls.map(_sourceFor));
      if (session != _session) return;
      _allLocal = sources.every(
        (s) => s is UriAudioSource && s.uri.isScheme('file'),
      );
      if (sources.length == 1) {
        await _player.setAudioSource(sources.first);
      } else {
        await _player.setAudioSources(sources);
      }
      if (session != _session) return;
      // play() completes when playback stops; don't await it.
      unawaited(_player.play());
    } catch (e) {
      debugPrint('Error playing audio: $e');
      if (session != _session) return;
      _errorController.add(_playErrorKey);
      await _player.stop();
      _setStatus(AudioStatus.idle);
    }
  }

  /// Plays a saved copy when there is one (works offline); otherwise streams
  /// and saves the file at the same time, so it's offline next time.
  Future<AudioSource> _sourceFor(String url) async {
    final uri = Uri.parse(url);
    final downloaded = await _downloads?.savedFile(url);
    if (downloaded != null) return AudioSource.file(downloaded.path);
    final cache = _cache;
    if (cache == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      return AudioSource.uri(uri);
    }
    try {
      final file = await cache.fileFor(url);
      if (await file.exists()) return AudioSource.file(file.path);
      // Experimental in just_audio, but stable in practice; the version is
      // pinned in pubspec.lock and covered by the playback tests.
      // ignore: experimental_member_use
      return LockCachingAudioSource(uri, cacheFile: file);
    } catch (e) {
      debugPrint('Audio cache unavailable: $e');
      return AudioSource.uri(uri);
    }
  }

  /// Error l10n key for a failed recording: when part of it isn't on the
  /// phone the likely cause is no internet, so suggest downloading.
  String get _playErrorKey =>
      _allLocal ? 'audio_error_play' : 'audio_error_not_downloaded';

  void _onPlayerState(PlayerState state) {
    if (_status.isTts || _status.mediaId == null) return;

    if (state.processingState == ProcessingState.completed) {
      // More repetitions to go: start the list again. Done here rather
      // than with a loop mode so it works the same on every platform.
      if (_repeatTotal == 0 || _repeatPass < _repeatTotal) {
        final session = _session;
        _setRepeatPass(_repeatPass + 1);
        unawaited(() async {
          try {
            await _player.seek(Duration.zero, index: 0);
            if (session != _session) return;
            unawaited(_player.play());
          } catch (_) {
            if (session == _session) unawaited(stop());
          }
        }());
        return;
      }
      // Finished: reset everything so icons go back to "play" and the
      // control bar hides.
      unawaited(stop());
      return;
    }

    final playing =
        state.playing && state.processingState != ProcessingState.idle;
    if (playing != _status.isPlaying) {
      _setStatus(
        AudioStatus(
          mediaId: _status.mediaId,
          title: _status.title,
          artist: _status.artist,
          isPlaying: playing,
          isPaused: !playing && state.processingState != ProcessingState.idle,
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Text to speech
  // ---------------------------------------------------------------------------

  /// Speaks [text]. [languageCode] is the language the *text* is written in
  /// (not the UI language). Tapping the same [mediaId] again stops it.
  Future<void> playTts(
    String text, {
    String? title,
    String? mediaId,
    String languageCode = 'en',
  }) {
    return _startTts(
      [_TtsSegment(text, _ttsLocale(languageCode))],
      title: title ?? 'Translation',
      mediaId: mediaId ?? text,
    );
  }

  /// Speaks the Arabic text, then the translation.
  ///
  /// [translationLang] is the language the *translation text* is written in.
  /// The app's dua/ayah translations are English, so this defaults to 'en'.
  Future<void> playArabicThenTranslation(
    String arabicText,
    String translationText, {
    String? title,
    String? mediaId,
    String translationLang = 'en',
  }) {
    return _startTts(
      [
        _TtsSegment(arabicText, 'ar-SA'),
        _TtsSegment(translationText, _ttsLocale(translationLang)),
      ],
      title: title ?? 'Dua Recitation',
      mediaId: mediaId ?? arabicText,
    );
  }

  Future<void> _startTts(
    List<_TtsSegment> segments, {
    required String title,
    required String mediaId,
  }) async {
    // Toggle: same item playing -> stop, paused -> resume.
    if (_status.mediaId == mediaId && _status.isTts) {
      if (_status.isPlaying) {
        await stop();
        return;
      }
      if (_status.isPaused) {
        await resume();
        return;
      }
    }

    ++_session;
    _repeatTotal = 1;
    _setRepeatPass(1);
    await _player.stop();
    await _stopTts();

    _ttsQueue
      ..clear()
      ..addAll(segments.where((s) => s.text.trim().isNotEmpty));
    _setStatus(
      AudioStatus(
        mediaId: mediaId,
        title: title,
        artist: 'AI Voice',
        isPlaying: true,
        isTts: true,
      ),
    );
    await _speakNext();
  }

  Future<void> _speakNext() async {
    if (_ttsQueue.isEmpty) {
      _currentSegment = null;
      _setStatus(AudioStatus.idle);
      return;
    }
    final session = _session;
    final segment = _ttsQueue.removeAt(0);
    _currentSegment = segment;
    try {
      // Without a voice for this language the phone would read the text
      // with another language's voice (e.g. Urdu read as English).
      final available = await _isVoiceAvailable(segment.locale);
      if (session != _session) return;
      if (!available) {
        _errorController.add('audio_error_voice_missing');
        _ttsQueue.clear();
        _currentSegment = null;
        _setStatus(AudioStatus.idle);
        return;
      }
      await _tts.setLanguage(segment.locale);
      if (session != _session) return;
      await _useBestVoice(segment.locale);
      if (session != _session) return;
      final result = await _tts.speak(segment.text);
      if (result == 0) {
        throw Exception('speak returned 0');
      }
    } catch (e) {
      debugPrint('TTS error: $e');
      if (session != _session) return;
      _errorController.add('audio_error_speech');
      _ttsQueue.clear();
      _currentSegment = null;
      _setStatus(AudioStatus.idle);
    }
  }

  void _onTtsSegmentDone() {
    if (!_status.isTts || !_status.isPlaying) return;
    unawaited(_speakNext());
  }

  Future<void> _stopTts() async {
    _ttsQueue.clear();
    _currentSegment = null;
    try {
      await _tts.stop();
    } catch (_) {}
  }

  /// Best voice per locale, looked up once (null = keep the default).
  final Map<String, Map<String, String>?> _bestVoices = {};

  /// Phones usually have a basic and a much more natural "high quality"
  /// voice per language, but the default is often the basic one. Pick the
  /// most natural installed voice for [locale].
  Future<void> _useBestVoice(String locale) async {
    try {
      if (!_bestVoices.containsKey(locale)) {
        final voices = await _tts.getVoices;
        _bestVoices[locale] =
            voices is List ? pickBestVoice(voices, locale) : null;
      }
      final voice = _bestVoices[locale];
      if (voice != null) await _tts.setVoice(voice);
    } catch (e) {
      debugPrint('Choosing a TTS voice failed: $e');
      _bestVoices[locale] = null;
    }
  }

  Future<bool> _isVoiceAvailable(String locale) async {
    try {
      final r = await _tts.isLanguageAvailable(locale);
      return r != false && r != 0;
    } catch (_) {
      return true; // unknown: try speaking anyway
    }
  }

  /// The most natural voice in [voices] (as returned by flutter_tts) for
  /// [locale], or null if none matches. Installed (offline) voices win over
  /// network ones of similar quality, so speech also works offline; voices
  /// not downloaded yet are skipped. Public for tests.
  @visibleForTesting
  static Map<String, String>? pickBestVoice(List voices, String locale) {
    final lang = locale.split(RegExp('[-_]')).first.toLowerCase();
    final region =
        locale.contains(RegExp('[-_]'))
            ? locale.split(RegExp('[-_]')).last.toUpperCase()
            : '';
    int quality(String? q) => switch ((q ?? '').toLowerCase()) {
      'very high' || 'premium' || '3' => 5,
      'high' || 'enhanced' || '2' => 4,
      'normal' || 'default' || '1' => 3,
      'low' => 2,
      'very low' => 1,
      _ => 3,
    };
    Map<String, String>? best;
    var bestScore = -1 << 30;
    for (final raw in voices) {
      if (raw is! Map) continue;
      final name = raw['name']?.toString();
      final vLocale = raw['locale']?.toString() ?? '';
      if (name == null || name.isEmpty) continue;
      final parts = vLocale.split(RegExp('[-_]'));
      if (parts.first.toLowerCase() != lang) continue;
      final features = raw['features']?.toString() ?? '';
      if (features.contains('notInstalled')) continue;
      var score = quality(raw['quality']?.toString()) * 10;
      if (raw['network_required']?.toString() == '1') score -= 15;
      if (region.isNotEmpty &&
          parts.length > 1 &&
          parts.last.toUpperCase() == region) {
        score += 1;
      }
      if (score > bestScore) {
        bestScore = score;
        best = {'name': name, 'locale': vLocale};
      }
    }
    return best;
  }

  String _ttsLocale(String languageCode) {
    switch (languageCode) {
      case 'ar':
        return 'ar-SA';
      case 'ur':
        return 'ur-PK';
      case 'fa':
        return 'fa-IR';
      case 'tr':
        return 'tr-TR';
      default:
        return 'en-US';
    }
  }

  // ---------------------------------------------------------------------------
  // Transport controls
  // ---------------------------------------------------------------------------

  Future<void> pause() async {
    if (!_status.isPlaying) return;
    if (_status.isTts) {
      // TTS can't reliably pause mid-sentence on all platforms; stop and
      // remember the current segment so resume() repeats it.
      final current = _currentSegment;
      ++_session;
      try {
        await _tts.stop();
      } catch (_) {}
      if (current != null) _ttsQueue.insert(0, current);
      _currentSegment = null;
      _setStatus(
        AudioStatus(
          mediaId: _status.mediaId,
          title: _status.title,
          artist: _status.artist,
          isPaused: true,
          isTts: true,
        ),
      );
    } else {
      await _player.pause();
    }
  }

  Future<void> resume() async {
    if (!_status.isPaused) return;
    if (_status.isTts) {
      ++_session;
      _setStatus(
        AudioStatus(
          mediaId: _status.mediaId,
          title: _status.title,
          artist: _status.artist,
          isPlaying: true,
          isTts: true,
        ),
      );
      await _speakNext();
    } else {
      if (_player.processingState == ProcessingState.completed) {
        await _player.seek(Duration.zero, index: 0);
      }
      unawaited(_player.play());
    }
  }

  Future<void> stop() async {
    ++_session;
    _repeatTotal = 1;
    _setRepeatPass(1);
    _setStatus(AudioStatus.idle);
    await _stopTts();
    try {
      await _player.stop();
    } catch (_) {}
  }

  Future<void> seek(Duration position) async {
    if (_status.isTts) return;
    await _player.seek(position);
  }

  void _setRepeatPass(int pass) {
    if (pass == _repeatPass) return;
    _repeatPass = pass;
    _repeatController.add(pass);
  }

  void _setStatus(AudioStatus status) {
    if (status == _status) return;
    _status = status;
    _statusController.add(status);
  }

  void dispose() {
    _player.dispose();
    _tts.stop();
    _statusController.close();
    _errorController.close();
    _repeatController.close();
  }
}

class _TtsSegment {
  final String text;
  final String locale;
  const _TtsSegment(this.text, this.locale);
}
