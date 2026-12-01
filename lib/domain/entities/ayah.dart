class Ayah {
  final int number;
  final String text;
  final String? translation;
  final int numberInSurah;
  final int juz;
  final int manzil;
  final int page;
  final int ruku;
  final int hizbQuarter;
  final String? audio;
  final List<String>? audioSecondary;

  /// Surah of this ayah. Set for para (juz) responses, which mix surahs;
  /// null when the ayahs come from a single-surah request.
  final int? surahNumber;
  final String? surahName;
  final String? surahEnglishName;

  Ayah({
    required this.number,
    required this.text,
    this.translation,
    required this.numberInSurah,
    required this.juz,
    required this.manzil,
    required this.page,
    required this.ruku,
    required this.hizbQuarter,
    this.audio,
    this.audioSecondary,
    this.surahNumber,
    this.surahName,
    this.surahEnglishName,
  });

  factory Ayah.fromJson(Map<String, dynamic> json) {
    return Ayah(
      number: json['number'],
      text: json['text'],
      numberInSurah: json['numberInSurah'],
      juz: json['juz'],
      manzil: json['manzil'],
      page: json['page'],
      ruku: json['ruku'],
      hizbQuarter: json['hizbQuarter'],
      audio: json['audio'],
      audioSecondary:
          json['audioSecondary'] != null
              ? List<String>.from(json['audioSecondary'])
              : null,
      surahNumber:
          json['surah'] is Map ? json['surah']['number'] as int? : null,
      surahName: json['surah'] is Map ? json['surah']['name'] as String? : null,
      surahEnglishName:
          json['surah'] is Map ? json['surah']['englishName'] as String? : null,
    );
  }

  Ayah copyWith({
    int? number,
    String? text,
    String? translation,
    int? numberInSurah,
    int? juz,
    int? manzil,
    int? page,
    int? ruku,
    int? hizbQuarter,
    String? audio,
    List<String>? audioSecondary,
    int? surahNumber,
    String? surahName,
    String? surahEnglishName,
  }) {
    return Ayah(
      number: number ?? this.number,
      text: text ?? this.text,
      translation: translation ?? this.translation,
      numberInSurah: numberInSurah ?? this.numberInSurah,
      juz: juz ?? this.juz,
      manzil: manzil ?? this.manzil,
      page: page ?? this.page,
      ruku: ruku ?? this.ruku,
      hizbQuarter: hizbQuarter ?? this.hizbQuarter,
      audio: audio ?? this.audio,
      audioSecondary: audioSecondary ?? this.audioSecondary,
      surahNumber: surahNumber ?? this.surahNumber,
      surahName: surahName ?? this.surahName,
      surahEnglishName: surahEnglishName ?? this.surahEnglishName,
    );
  }
}
