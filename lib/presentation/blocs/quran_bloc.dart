import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/repositories/quran_repository.dart';
import '../../domain/entities/surah.dart';

// Events
abstract class QuranEvent {}

/// Loads the surah list (cache first). [forceRefresh] is for
/// pull-to-refresh. [languageCode] (optional) selects the translation
/// edition exposed as [QuranLoaded.translationEdition].
class LoadSurahs extends QuranEvent {
  final bool forceRefresh;
  final String? languageCode;
  LoadSurahs({this.forceRefresh = false, this.languageCode});
}

/// Changes the translation language without reloading the list.
class ChangeQuranLanguage extends QuranEvent {
  final String languageCode;
  ChangeQuranLanguage(this.languageCode);
}

/// The user's own choice of translation language, independent of the app
/// language. null = "Same as app language" (stored as [QuranBloc.sameAsApp];
/// with no choice at all the translation is Urdu).
class SetTranslationLanguage extends QuranEvent {
  final String? languageCode;
  SetTranslationLanguage(this.languageCode);
}

/// The user's translator (an edition such as `ur.maududi`) for its language.
class SetTranslationEdition extends QuranEvent {
  final String edition;
  SetTranslationEdition(this.edition);
}

// States
abstract class QuranState {}

class QuranInitial extends QuranState {}

class QuranLoading extends QuranState {}

class QuranLoaded extends QuranState {
  final List<Surah> surahs;

  /// True when a refresh failed and [surahs] is the previously loaded list.
  final bool refreshFailed;

  /// alquran.cloud edition to pass to
  /// `QuranRepository.getSurahWithTranslation(n, translationEdition: ...)`.
  final String translationEdition;

  QuranLoaded(
    this.surahs, {
    this.refreshFailed = false,
    this.translationEdition = QuranRepository.defaultTranslationEdition,
  });
}

/// Load failed. [message] is technical detail for logging only; the UI shows
/// a localized, friendly message and a Retry button.
class QuranError extends QuranState {
  final String message;
  QuranError(this.message);
}

// BLoC
class QuranBloc extends Bloc<QuranEvent, QuranState> {
  final QuranRepository repository;

  String _edition = QuranRepository.defaultTranslationEdition;

  /// Current translation edition (see [QuranRepository.translationEditionFor]).
  String get translationEdition => _edition;

  /// Stores [SetTranslationLanguage]; optional so tests can omit it.
  final SharedPreferences? prefs;
  static const translationLangKey = 'quran_translation_lang';

  String _appLanguage = 'en';

  /// Translation shown until the user picks one: Urdu, whatever the app
  /// language (tester feedback: most readers want the Urdu translation and
  /// had to switch the whole app to Urdu to get it).
  static const defaultTranslationLanguage = 'ur';

  /// Stored for "Same as app language".
  static const sameAsApp = 'app';

  /// Raw stored choice: null (never chosen, Urdu), [sameAsApp], or a code.
  String? get chosenTranslationLanguage => prefs?.getString(translationLangKey);

  /// Language actually used for the translation.
  String get translationLanguage => switch (chosenTranslationLanguage) {
    null => defaultTranslationLanguage,
    sameAsApp => _appLanguage,
    final code => code,
  };

  /// Chosen translator; used while its language is the translation language.
  static const translationEditionKey = 'quran_translation_edition';
  String? get chosenEdition => prefs?.getString(translationEditionKey);

  void _updateEdition() {
    final lang = translationLanguage;
    final chosen = chosenEdition;
    _edition =
        chosen != null &&
                chosen.split('.').first == lang &&
                QuranRepository.isKnownEdition(chosen)
            ? chosen
            : QuranRepository.translationEditionFor(lang);
  }

  QuranBloc(this.repository, {this.prefs}) : super(QuranInitial()) {
    _updateEdition();
    on<LoadSurahs>((event, emit) async {
      if (event.languageCode != null) {
        _appLanguage = event.languageCode!;
        _updateEdition();
      }
      // Keep showing an already-loaded list during a pull-to-refresh.
      if (state is! QuranLoaded) emit(QuranLoading());
      try {
        final surahs = await repository.getSurahs(
          forceRefresh: event.forceRefresh,
        );
        emit(QuranLoaded(surahs, translationEdition: _edition));
      } catch (e) {
        debugPrint('Quran load failed: $e');
        final current = state;
        if (current is QuranLoaded) {
          // Keep stale data on refresh error, but let the UI know.
          emit(
            QuranLoaded(
              current.surahs,
              refreshFailed: true,
              translationEdition: _edition,
            ),
          );
          return;
        }
        emit(QuranError(e.toString().replaceFirst('Exception: ', '')));
      }
    });

    on<ChangeQuranLanguage>((event, emit) {
      _appLanguage = event.languageCode;
      _updateEdition();
      final current = state;
      if (current is QuranLoaded) {
        emit(QuranLoaded(current.surahs, translationEdition: _edition));
      }
    });

    on<SetTranslationEdition>((event, emit) async {
      await prefs?.setString(translationEditionKey, event.edition);
      // Picking a translator also picks its language.
      await prefs?.setString(
        translationLangKey,
        event.edition.split('.').first,
      );
      _updateEdition();
      final current = state;
      if (current is QuranLoaded) {
        emit(QuranLoaded(current.surahs, translationEdition: _edition));
      }
    });

    on<SetTranslationLanguage>((event, emit) async {
      // null = "Same as app language" (stored, so it isn't the Urdu default).
      await prefs?.setString(
        translationLangKey,
        event.languageCode ?? sameAsApp,
      );
      _updateEdition();
      final current = state;
      if (current is QuranLoaded) {
        emit(QuranLoaded(current.surahs, translationEdition: _edition));
      }
    });
  }
}
