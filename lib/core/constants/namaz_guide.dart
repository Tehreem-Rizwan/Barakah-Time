/// Content of the Namaz page: the words of a two-rakat prayer, in order,
/// following the Hanafi madhab, with translations for the app languages.
///
/// Quran parts ([NamazStep.ayahs]) take their Arabic and translation from
/// the bundled Quran (same text and translators as the Quran reader); the
/// other parts carry their own text below. Arabic needs no translation.
///
/// Please have a scholar review any change to this file.
library;

import '../utils/quran_marks.dart';

class NamazStep {
  const NamazStep({
    required this.key,
    this.arabic,
    this.meanings = const {},
    this.ayahs = const [],
  });

  /// l10n key of the step title (e.g. `namaz_thana`).
  final String key;

  /// Arabic words (null for Quran steps).
  final String? arabic;

  /// Translation by language code (en, ur, fa, tr).
  final Map<String, String> meanings;

  /// Global ayah numbers (1..6236) for Quran steps, read from the bundle.
  final List<int> ayahs;

  bool get isQuran => ayahs.isNotEmpty;
}

/// Global number of Al-Fatihah 1:1 (the bismillah); its translation is
/// shown before Al-Ikhlas, whose bundled first ayah starts with it.
const int kBismillahAyah = 1;

final List<NamazStep> kNamazSteps = [
  const NamazStep(
    key: 'namaz_takbir',
    arabic: 'اللّٰهُ أَكْبَرُ',
    meanings: {
      'en': 'Allah is the Greatest.',
      'ur': 'اللہ سب سے بڑا ہے۔',
      'fa': 'خدا بزرگ‌تر است.',
      'tr': 'Allah en büyüktür.',
    },
  ),
  const NamazStep(
    key: 'namaz_thana',
    arabic:
        'سُبْحَانَكَ اللّٰهُمَّ وَبِحَمْدِكَ، وَتَبَارَكَ اسْمُكَ، '
        'وَتَعَالٰى جَدُّكَ، وَلَا إِلٰهَ غَيْرُكَ',
    meanings: {
      'en':
          'Glory be to You, O Allah, and praise be to You. Blessed is Your '
          'name, exalted is Your majesty, and there is no god but You.',
      'ur':
          'اے اللہ! تو پاک ہے اور تیری ہی تعریف ہے، تیرا نام بابرکت ہے، '
          'تیری شان بلند ہے، اور تیرے سوا کوئی معبود نہیں۔',
      'fa':
          'خدایا، تو پاک و منزهی و ستایش از آنِ توست. نامت پربرکت است، '
          'شکوهت والاست و معبودی جز تو نیست.',
      'tr':
          'Allah\'ım! Seni her türlü noksanlıktan tenzih eder, Sana hamd '
          'ederim. Senin adın mübarektir, şanın yücedir ve Senden başka '
          'ilah yoktur.',
    },
  ),
  const NamazStep(
    key: 'namaz_taawwudh',
    arabic: 'أَعُوذُ بِاللّٰهِ مِنَ الشَّيْطَانِ الرَّجِيمِ',
    meanings: {
      'en': 'I seek refuge in Allah from Satan, the accursed.',
      'ur': 'میں شیطان مردود سے اللہ کی پناہ مانگتا ہوں۔',
      'fa': 'از شیطان رانده‌شده به خدا پناه می‌برم.',
      'tr': 'Kovulmuş şeytandan Allah\'a sığınırım.',
    },
  ),
  const NamazStep(key: 'namaz_fatiha', ayahs: [1, 2, 3, 4, 5, 6, 7]),
  const NamazStep(
    key: 'namaz_ameen',
    arabic: 'آمِين',
    meanings: {
      'en': 'O Allah, accept our prayer.',
      'ur': 'اے اللہ! قبول فرما۔',
      'fa': 'خدایا، بپذیر.',
      'tr': 'Allah\'ım, kabul et.',
    },
  ),
  NamazStep(
    key: 'namaz_surah',
    ayahs: [for (var a = 1; a <= 4; a++) QuranMarks.globalAyah(112, a)],
  ),
  const NamazStep(
    key: 'namaz_ruku',
    arabic: 'سُبْحَانَ رَبِّيَ الْعَظِيمِ',
    meanings: {
      'en': 'Glory be to my Lord, the Most Great.',
      'ur': 'پاک ہے میرا رب جو عظمت والا ہے۔',
      'fa': 'پاک است پروردگار بزرگ من.',
      'tr': 'Yüce Rabbimi her türlü noksanlıktan tenzih ederim.',
    },
  ),
  const NamazStep(
    key: 'namaz_qawmah',
    arabic: 'سَمِعَ اللّٰهُ لِمَنْ حَمِدَهُ، رَبَّنَا لَكَ الْحَمْدُ',
    meanings: {
      'en':
          'Allah hears the one who praises Him. Our Lord, to You belongs '
          'all praise.',
      'ur':
          'اللہ نے اس کی سن لی جس نے اس کی تعریف کی۔ اے ہمارے رب! تمام '
          'تعریفیں تیرے ہی لیے ہیں۔',
      'fa':
          'خدا ستایش کسی را که او را بستاید می‌شنود. پروردگارا، ستایش از '
          'آنِ توست.',
      'tr':
          'Allah, Kendisine hamd edeni işitir. Rabbimiz, hamd Sana mahsustur.',
    },
  ),
  const NamazStep(
    key: 'namaz_sajdah',
    arabic: 'سُبْحَانَ رَبِّيَ الْأَعْلٰى',
    meanings: {
      'en': 'Glory be to my Lord, the Most High.',
      'ur': 'پاک ہے میرا رب جو سب سے بلند ہے۔',
      'fa': 'پاک است پروردگار والای من.',
      'tr': 'En yüce Rabbimi her türlü noksanlıktan tenzih ederim.',
    },
  ),
  const NamazStep(
    key: 'namaz_tashahhud',
    arabic:
        'التَّحِيَّاتُ لِلّٰهِ وَالصَّلَوَاتُ وَالطَّيِّبَاتُ، السَّلَامُ '
        'عَلَيْكَ أَيُّهَا النَّبِيُّ وَرَحْمَةُ اللّٰهِ وَبَرَكَاتُهُ، '
        'السَّلَامُ عَلَيْنَا وَعَلٰى عِبَادِ اللّٰهِ الصَّالِحِينَ، '
        'أَشْهَدُ أَنْ لَا إِلٰهَ إِلَّا اللّٰهُ، وَأَشْهَدُ أَنَّ مُحَمَّدًا '
        'عَبْدُهُ وَرَسُولُهُ',
    meanings: {
      'en':
          'All greetings, prayers and good things are for Allah. Peace be '
          'upon you, O Prophet, and the mercy of Allah and His blessings. '
          'Peace be upon us and upon the righteous servants of Allah. I '
          'bear witness that there is no god but Allah, and I bear witness '
          'that Muhammad is His servant and Messenger.',
      'ur':
          'تمام قولی، بدنی اور مالی عبادتیں اللہ ہی کے لیے ہیں۔ اے نبی! آپ '
          'پر سلام ہو اور اللہ کی رحمت اور اس کی برکتیں۔ ہم پر اور اللہ کے '
          'نیک بندوں پر سلام ہو۔ میں گواہی دیتا ہوں کہ اللہ کے سوا کوئی '
          'معبود نہیں، اور میں گواہی دیتا ہوں کہ محمد ﷺ اس کے بندے اور رسول '
          'ہیں۔',
      'fa':
          'همهٔ درودها، نمازها و پاکی‌ها از آنِ خداست. سلام بر تو ای پیامبر، '
          'و رحمت و برکات خدا بر تو باد. سلام بر ما و بر بندگان شایستهٔ خدا. '
          'گواهی می‌دهم که معبودی جز خدا نیست و گواهی می‌دهم که محمد بنده و '
          'فرستادهٔ اوست.',
      'tr':
          'Bütün tahiyyeler, dualar ve güzel sözler Allah içindir. Ey '
          'Peygamber! Allah\'ın selamı, rahmeti ve bereketi senin üzerine '
          'olsun. Selam bizim ve Allah\'ın salih kullarının üzerine olsun. '
          'Şehadet ederim ki Allah\'tan başka ilah yoktur ve yine şehadet '
          'ederim ki Muhammed O\'nun kulu ve elçisidir.',
    },
  ),
  const NamazStep(
    key: 'namaz_durood',
    arabic:
        'اللّٰهُمَّ صَلِّ عَلٰى مُحَمَّدٍ وَعَلٰى آلِ مُحَمَّدٍ، كَمَا '
        'صَلَّيْتَ عَلٰى إِبْرَاهِيمَ وَعَلٰى آلِ إِبْرَاهِيمَ، إِنَّكَ '
        'حَمِيدٌ مَجِيدٌ. اللّٰهُمَّ بَارِكْ عَلٰى مُحَمَّدٍ وَعَلٰى آلِ '
        'مُحَمَّدٍ، كَمَا بَارَكْتَ عَلٰى إِبْرَاهِيمَ وَعَلٰى آلِ '
        'إِبْرَاهِيمَ، إِنَّكَ حَمِيدٌ مَجِيدٌ',
    meanings: {
      'en':
          'O Allah, send prayers upon Muhammad and the family of Muhammad, '
          'as You sent prayers upon Ibrahim and the family of Ibrahim; '
          'indeed You are Praiseworthy, Glorious. O Allah, bless Muhammad '
          'and the family of Muhammad, as You blessed Ibrahim and the family '
          'of Ibrahim; indeed You are Praiseworthy, Glorious.',
      'ur':
          'اے اللہ! محمد ﷺ پر اور محمد ﷺ کی آل پر رحمت نازل فرما، جیسے تو نے '
          'ابراہیم علیہ السلام پر اور ابراہیم علیہ السلام کی آل پر رحمت نازل '
          'فرمائی، بے شک تو تعریف والا، بزرگی والا ہے۔ اے اللہ! محمد ﷺ پر اور '
          'محمد ﷺ کی آل پر برکت نازل فرما، جیسے تو نے ابراہیم علیہ السلام پر '
          'اور ابراہیم علیہ السلام کی آل پر برکت نازل فرمائی، بے شک تو تعریف '
          'والا، بزرگی والا ہے۔',
      'fa':
          'خدایا، بر محمد و خاندان محمد درود فرست، همان‌گونه که بر ابراهیم و '
          'خاندان ابراهیم درود فرستادی؛ همانا تو ستوده و بزرگواری. خدایا، بر '
          'محمد و خاندان محمد برکت فرست، همان‌گونه که بر ابراهیم و خاندان '
          'ابراهیم برکت فرستادی؛ همانا تو ستوده و بزرگواری.',
      'tr':
          'Allah\'ım! İbrahim\'e ve İbrahim\'in ailesine rahmet ettiğin gibi '
          'Muhammed\'e ve Muhammed\'in ailesine de rahmet et. Şüphesiz Sen '
          'övülmeye layıksın, şanı yücesin. Allah\'ım! İbrahim\'e ve '
          'İbrahim\'in ailesine bereket verdiğin gibi Muhammed\'e ve '
          'Muhammed\'in ailesine de bereket ver. Şüphesiz Sen övülmeye '
          'layıksın, şanı yücesin.',
    },
  ),
  // Surah Ibrahim 14:40–41.
  NamazStep(
    key: 'namaz_dua',
    ayahs: [QuranMarks.globalAyah(14, 40), QuranMarks.globalAyah(14, 41)],
  ),
  const NamazStep(
    key: 'namaz_salam',
    arabic: 'السَّلَامُ عَلَيْكُمْ وَرَحْمَةُ اللّٰهِ',
    meanings: {
      'en': 'Peace be upon you and the mercy of Allah.',
      'ur': 'تم پر سلامتی ہو اور اللہ کی رحمت۔',
      'fa': 'سلام و رحمت خدا بر شما باد.',
      'tr': 'Allah\'ın selamı ve rahmeti üzerinize olsun.',
    },
  ),
];

/// Heading above the instructions, by translation language.
const Map<String, String> kNamazHowLabel = {
  'ur': 'کیسے ادا کریں',
  'en': 'How to perform',
  'fa': 'چگونه انجام دهیم',
  'tr': 'Nasıl yapılır',
};

/// What to do at each step and how (Hanafi), by step key, then language.
/// One instruction per line.
const Map<String, Map<String, String>> kNamazHow = {
  'namaz_takbir': {
    'ur':
        'قبلہ رخ سیدھے کھڑے ہوں اور دل میں نماز کی نیت کریں۔\n'
        'دونوں ہاتھ کانوں تک اٹھائیں (انگوٹھے کانوں کی لو کے برابر) اور «اللّٰهُ أَكْبَرُ» کہیں۔ خواتین ہاتھ کندھوں تک اٹھائیں۔\n'
        'پھر ہاتھ ناف کے نیچے باندھیں، دایاں ہاتھ بائیں ہاتھ کے اوپر۔ خواتین ہاتھ سینے پر باندھیں۔\n'
        'نظر سجدے کی جگہ پر رکھیں۔',
    'en':
        'Stand straight facing the Qibla and make the intention for the prayer in your heart.\n'
        'Raise both hands to your ears (thumbs level with the earlobes) and say «Allahu Akbar». Women raise their hands to the shoulders.\n'
        'Then fold your hands below the navel, right hand over the left. Women fold their hands on the chest.\n'
        'Keep your eyes on the place of sajdah.',
    'fa':
        'رو به قبله راست بایستید و در دل نیت نماز کنید.\n'
        'هر دو دست را تا گوش‌ها بالا ببرید (شست‌ها برابر نرمهٔ گوش) و «اللّٰهُ أَكْبَرُ» بگویید. بانوان دست‌ها را تا شانه بالا ببرند.\n'
        'سپس دست‌ها را زیر ناف ببندید، دست راست روی دست چپ. بانوان دست‌ها را روی سینه ببندند.\n'
        'نگاه خود را به جای سجده بدوزید.',
    'tr':
        'Kıbleye dönük dik durun ve kalbinizle namaza niyet edin.\n'
        'İki elinizi kulaklarınıza kadar kaldırın (başparmaklar kulak memesi hizasında) ve «Allahu Ekber» deyin. Kadınlar ellerini omuz hizasına kaldırır.\n'
        'Sonra ellerinizi göbeğin altında, sağ el sol elin üstünde olacak şekilde bağlayın. Kadınlar ellerini göğüs üzerinde bağlar.\n'
        'Gözünüzü secde yerine çevirin.',
  },
  'namaz_thana': {
    'ur':
        'ہاتھ باندھے کھڑے رہیں اور آہستہ آواز میں ثنا پڑھیں۔\n'
        'ثنا صرف پہلی رکعت کے شروع میں پڑھی جاتی ہے۔',
    'en':
        'Stay standing with hands folded and recite the Thana quietly.\n'
        'The Thana is recited only at the start of the first rakat.',
    'fa':
        'با دست‌های بسته بایستید و ثنا را آهسته بخوانید.\n'
        'ثنا فقط در آغاز رکعت اول خوانده می‌شود.',
    'tr':
        'Elleriniz bağlı olarak ayakta durun ve Sübhaneke duasını sessizce okuyun.\n'
        'Sübhaneke yalnızca birinci rekâtın başında okunur.',
  },
  'namaz_taawwudh': {
    'ur':
        'ثنا کے بعد آہستہ «أَعُوذُ بِاللّٰهِ...» پڑھیں، پھر آہستہ «بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحِيمِ» پڑھیں۔\n'
        'امام کے پیچھے نماز پڑھ رہے ہوں تو ثنا کے بعد خاموش رہیں۔',
    'en':
        'After the Thana, quietly say «A‘udhu billahi…», then quietly say «Bismillahir Rahmanir Rahim».\n'
        'If you are praying behind an imam, stay silent after the Thana.',
    'fa':
        'پس از ثنا آهسته «أَعُوذُ بِاللّٰهِ...» و سپس آهسته «بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحِيمِ» بگویید.\n'
        'اگر پشت سر امام نماز می‌خوانید، پس از ثنا ساکت بمانید.',
    'tr':
        'Sübhaneke\'den sonra sessizce «Eûzü billâhi…», ardından sessizce «Bismillâhirrahmânirrahîm» deyin.\n'
        'İmamın arkasında kılıyorsanız Sübhaneke\'den sonra susun.',
  },
  'namaz_fatiha': {
    'ur':
        'کھڑے ہو کر سورۃ الفاتحہ پڑھیں۔ یہ ہر رکعت میں پڑھی جاتی ہے۔\n'
        'امام کے پیچھے ہوں تو خود نہ پڑھیں، خاموش رہ کر سنیں۔',
    'en':
        'Standing, recite Surah Al-Fatihah. It is recited in every rakat.\n'
        'Behind an imam, do not recite it yourself; stay silent and listen.',
    'fa':
        'ایستاده سورهٔ فاتحه را بخوانید. در هر رکعت خوانده می‌شود.\n'
        'پشت سر امام خودتان نخوانید؛ ساکت باشید و گوش دهید.',
    'tr':
        'Ayakta Fâtiha suresini okuyun. Her rekâtta okunur.\n'
        'İmamın arkasında kendiniz okumayın; susun ve dinleyin.',
  },
  'namaz_ameen': {
    'ur':
        'سورۃ الفاتحہ ختم ہونے پر آہستہ آواز میں «آمین» کہیں۔\n'
        'امام کے پیچھے، امام کے «وَلَا الضَّالِّينَ» کہنے پر آہستہ آمین کہیں۔',
    'en':
        'When Al-Fatihah ends, say «Ameen» quietly.\n'
        'Behind an imam, say Ameen quietly when the imam says «wa lad-dallin».',
    'fa':
        'پس از پایان فاتحه آهسته «آمین» بگویید.\n'
        'پشت سر امام، وقتی امام «وَلَا الضَّالِّينَ» گفت آهسته آمین بگویید.',
    'tr':
        'Fâtiha bitince sessizce «Âmin» deyin.\n'
        'İmamın arkasında, imam «velad-dâllîn» deyince sessizce âmin deyin.',
  },
  'namaz_surah': {
    'ur':
        'الفاتحہ کے بعد کوئی سورت یا کم از کم تین چھوٹی آیتیں پڑھیں، مثلاً سورۃ الاخلاص۔\n'
        'فرض نماز کی پہلی دو رکعتوں میں سورت ملائیں؛ تیسری اور چوتھی رکعت میں صرف الفاتحہ پڑھیں۔ سنت اور نفل کی ہر رکعت میں سورت ملائیں۔\n'
        'امام کے پیچھے خاموش رہیں۔',
    'en':
        'After Al-Fatihah, recite a surah or at least three short ayahs, for example Surah Al-Ikhlas.\n'
        'In a fard prayer add a surah in the first two rakats; in the third and fourth recite only Al-Fatihah. In sunnah and nafl prayers add a surah in every rakat.\n'
        'Behind an imam, stay silent.',
    'fa':
        'پس از فاتحه یک سوره یا دست‌کم سه آیهٔ کوتاه بخوانید، مثلاً سورهٔ اخلاص.\n'
        'در نماز فرض در دو رکعت اول سوره بخوانید؛ در رکعت سوم و چهارم فقط فاتحه. در نماز سنت و نفل در هر رکعت سوره بخوانید.\n'
        'پشت سر امام ساکت باشید.',
    'tr':
        'Fâtiha\'dan sonra bir sure ya da en az üç kısa âyet okuyun, örneğin İhlâs suresi.\n'
        'Farz namazda ilk iki rekâtta sure ekleyin; üçüncü ve dördüncü rekâtta yalnızca Fâtiha okuyun. Sünnet ve nafile namazlarda her rekâtta sure ekleyin.\n'
        'İmamın arkasında susun.',
  },
  'namaz_ruku': {
    'ur':
        '«اللّٰهُ أَكْبَرُ» کہتے ہوئے رکوع میں جائیں۔\n'
        'دونوں ہاتھوں سے گھٹنے پکڑیں، انگلیاں کھلی رکھیں، کمر اور سر ایک سیدھ میں رکھیں۔\n'
        'کم از کم تین بار «سُبْحَانَ رَبِّيَ الْعَظِيمِ» پڑھیں۔',
    'en':
        'Say «Allahu Akbar» and bow into ruku.\n'
        'Hold your knees with both hands, fingers spread, keeping your back and head in one straight line.\n'
        'Say «Subhana Rabbiyal Azim» at least three times.',
    'fa':
        'با گفتن «اللّٰهُ أَكْبَرُ» به رکوع بروید.\n'
        'با هر دو دست زانوها را بگیرید، انگشتان باز، و پشت و سر را در یک خط صاف نگه دارید.\n'
        'دست‌کم سه بار «سُبْحَانَ رَبِّيَ الْعَظِيمِ» بگویید.',
    'tr':
        '«Allahu Ekber» diyerek rükûya eğilin.\n'
        'İki elinizle dizlerinizi tutun, parmaklar açık, sırtınız ve başınız düz bir çizgide olsun.\n'
        'En az üç kez «Sübhâne Rabbiye\'l-Azîm» deyin.',
  },
  'namaz_qawmah': {
    'ur':
        '«سَمِعَ اللّٰهُ لِمَنْ حَمِدَهُ» کہتے ہوئے سیدھے کھڑے ہو جائیں، ہاتھ دونوں طرف چھوڑ دیں۔\n'
        'کھڑے ہو کر «رَبَّنَا لَكَ الْحَمْدُ» کہیں۔ امام کے پیچھے صرف «رَبَّنَا لَكَ الْحَمْدُ» کہیں۔\n'
        'ایک لمحہ اطمینان سے کھڑے رہیں، پھر سجدے میں جائیں۔',
    'en':
        'Rise saying «Sami‘ Allahu liman hamidah» and stand straight, hands at your sides.\n'
        'Standing, say «Rabbana lakal hamd». Behind an imam, say only «Rabbana lakal hamd».\n'
        'Stand still for a moment, then go down into sajdah.',
    'fa':
        'با گفتن «سَمِعَ اللّٰهُ لِمَنْ حَمِدَهُ» راست بایستید و دست‌ها را در دو طرف رها کنید.\n'
        'ایستاده «رَبَّنَا لَكَ الْحَمْدُ» بگویید. پشت سر امام فقط «رَبَّنَا لَكَ الْحَمْدُ» بگویید.\n'
        'لحظه‌ای آرام بایستید، سپس به سجده بروید.',
    'tr':
        '«Semi‘allâhu limen hamideh» diyerek doğrulun, elleriniz yanlarda olsun.\n'
        'Ayakta «Rabbenâ leke\'l-hamd» deyin. İmamın arkasında yalnızca «Rabbenâ leke\'l-hamd» deyin.\n'
        'Bir an sükûnetle durun, sonra secdeye gidin.',
  },
  'namaz_sajdah': {
    'ur':
        '«اللّٰهُ أَكْبَرُ» کہتے ہوئے سجدے میں جائیں: پہلے گھٹنے، پھر ہاتھ، پھر ناک اور پیشانی زمین پر رکھیں۔\n'
        'ہاتھ کانوں کے برابر زمین پر رکھیں، انگلیاں ملی ہوئی اور قبلہ رخ؛ دونوں پاؤں کی انگلیاں قبلہ کی طرف مڑی ہوں۔ مرد کہنیاں زمین سے اور پیٹ رانوں سے الگ رکھیں؛ خواتین سمٹ کر سجدہ کریں۔\n'
        'کم از کم تین بار «سُبْحَانَ رَبِّيَ الْأَعْلٰى» پڑھیں۔\n'
        '«اللّٰهُ أَكْبَرُ» کہہ کر اطمینان سے بیٹھیں، پھر «اللّٰهُ أَكْبَرُ» کہہ کر دوسرا سجدہ اسی طرح کریں۔\n'
        'دوسرے سجدے کے بعد «اللّٰهُ أَكْبَرُ» کہتے ہوئے اگلی رکعت کے لیے کھڑے ہو جائیں اور الفاتحہ سے شروع کریں (ثنا دوبارہ نہ پڑھیں)۔',
    'en':
        'Say «Allahu Akbar» and go down into sajdah: first the knees, then the hands, then the nose and forehead on the ground.\n'
        'Place your hands level with your ears, fingers together and pointing to the Qibla; the toes of both feet bent towards the Qibla. Men keep the elbows off the ground and the stomach away from the thighs; women keep the body close together.\n'
        'Say «Subhana Rabbiyal A‘la» at least three times.\n'
        'Say «Allahu Akbar» and sit calmly, then say «Allahu Akbar» and make the second sajdah the same way.\n'
        'After the second sajdah, say «Allahu Akbar» and stand up for the next rakat, starting from Al-Fatihah (do not recite the Thana again).',
    'fa':
        'با گفتن «اللّٰهُ أَكْبَرُ» به سجده بروید: اول زانوها، سپس دست‌ها، سپس بینی و پیشانی را بر زمین بگذارید.\n'
        'دست‌ها را برابر گوش‌ها بر زمین بگذارید، انگشتان به هم چسبیده و رو به قبله؛ انگشتان هر دو پا به سوی قبله خم شده باشد. مردان آرنج‌ها را از زمین و شکم را از ران‌ها جدا نگه دارند؛ بانوان جمع‌وجور سجده کنند.\n'
        'دست‌کم سه بار «سُبْحَانَ رَبِّيَ الْأَعْلٰى» بگویید.\n'
        'با گفتن «اللّٰهُ أَكْبَرُ» آرام بنشینید، سپس با «اللّٰهُ أَكْبَرُ» سجدهٔ دوم را به همین شکل انجام دهید.\n'
        'پس از سجدهٔ دوم با گفتن «اللّٰهُ أَكْبَرُ» برای رکعت بعد برخیزید و از فاتحه شروع کنید (ثنا را دوباره نخوانید).',
    'tr':
        '«Allahu Ekber» diyerek secdeye gidin: önce dizler, sonra eller, sonra burun ve alın yere konur.\n'
        'Ellerinizi kulak hizasında yere koyun, parmaklar bitişik ve kıbleye dönük; iki ayağın parmakları kıbleye doğru bükülü olsun. Erkekler dirseklerini yerden, karınlarını uyluklarından ayrı tutar; kadınlar toplu secde eder.\n'
        'En az üç kez «Sübhâne Rabbiye\'l-A‘lâ» deyin.\n'
        '«Allahu Ekber» diyerek sükûnetle oturun, sonra «Allahu Ekber» diyerek ikinci secdeyi aynı şekilde yapın.\n'
        'İkinci secdeden sonra «Allahu Ekber» diyerek sonraki rekât için kalkın ve Fâtiha ile başlayın (Sübhaneke tekrar okunmaz).',
  },
  'namaz_tashahhud': {
    'ur':
        'دو رکعتوں کے بعد بیٹھ جائیں (قعدہ)۔ مرد بایاں پاؤں بچھا کر اس پر بیٹھیں اور دایاں پاؤں کھڑا رکھیں، انگلیاں قبلہ رخ۔ خواتین دونوں پاؤں دائیں طرف نکال کر بیٹھیں۔\n'
        'ہاتھ رانوں پر گھٹنوں کے قریب رکھیں اور تشہد (التحیات) پڑھیں۔\n'
        '«أَشْهَدُ أَنْ لَا إِلٰهَ» پر دائیں ہاتھ کی شہادت کی انگلی اٹھائیں اور «إِلَّا اللّٰهُ» پر نیچے کر لیں۔\n'
        'تین یا چار رکعت والی نماز کے پہلے قعدہ میں صرف تشہد پڑھ کر «اللّٰهُ أَكْبَرُ» کہتے ہوئے کھڑے ہو جائیں۔',
    'en':
        'After two rakats, sit down (qa‘dah). Men lay the left foot flat and sit on it, keeping the right foot upright with toes towards the Qibla. Women sit with both feet out to the right side.\n'
        'Place your hands on your thighs near the knees and recite the Tashahhud (At-Tahiyyat).\n'
        'At «ashhadu an la ilaha» raise the index finger of the right hand, and lower it at «illallah».\n'
        'In a prayer of three or four rakats, at the first sitting recite only the Tashahhud, then say «Allahu Akbar» and stand up.',
    'fa':
        'پس از دو رکعت بنشینید (قعده). مردان پای چپ را پهن کرده روی آن بنشینند و پای راست را با انگشتان رو به قبله راست نگه دارند. بانوان هر دو پا را به سمت راست بیرون آورده بنشینند.\n'
        'دست‌ها را روی ران‌ها نزدیک زانو بگذارید و تشهد (التحیات) را بخوانید.\n'
        'در «أَشْهَدُ أَنْ لَا إِلٰهَ» انگشت سبابهٔ دست راست را بالا ببرید و در «إِلَّا اللّٰهُ» پایین بیاورید.\n'
        'در نماز سه یا چهار رکعتی، در قعدهٔ اول فقط تشهد را بخوانید و با گفتن «اللّٰهُ أَكْبَرُ» برخیزید.',
    'tr':
        'İki rekâttan sonra oturun (ka‘de). Erkekler sol ayağını yere yayıp üzerine oturur, sağ ayağını parmakları kıbleye dönük dik tutar. Kadınlar iki ayağını sağ tarafa çıkararak oturur.\n'
        'Ellerinizi dizlere yakın uyluklarınızın üzerine koyun ve Tahiyyat\'ı okuyun.\n'
        '«Eşhedü en lâ ilâhe» derken sağ elin şehadet parmağını kaldırın, «illallah» derken indirin.\n'
        'Üç veya dört rekâtlı namazın ilk oturuşunda yalnızca Tahiyyat\'ı okuyup «Allahu Ekber» diyerek kalkın.',
  },
  'namaz_durood': {
    'ur': 'آخری قعدہ میں تشہد کے بعد بیٹھے بیٹھے درودِ ابراہیمی پڑھیں۔',
    'en':
        'In the last sitting, after the Tashahhud, stay seated and recite the Durood Ibrahim.',
    'fa': 'در قعدهٔ آخر، پس از تشهد، نشسته درود ابراهیمی را بخوانید.',
    'tr':
        'Son oturuşta Tahiyyat\'tan sonra oturarak Salli-Bârik dualarını okuyun.',
  },
  'namaz_dua': {
    'ur':
        'درود کے بعد بیٹھے بیٹھے یہ دعا یا قرآن و حدیث کی کوئی اور دعا پڑھیں۔',
    'en':
        'After the Durood, still seated, recite this dua or another dua from the Quran or Hadith.',
    'fa': 'پس از درود، نشسته این دعا یا دعای دیگری از قرآن و حدیث را بخوانید.',
    'tr':
        'Salli-Bârik\'ten sonra oturarak bu duayı ya da Kur\'an ve hadisten başka bir duayı okuyun.',
  },
  'namaz_salam': {
    'ur':
        'پہلے دائیں طرف منہ پھیر کر «السَّلَامُ عَلَيْكُمْ وَرَحْمَةُ اللّٰهِ» کہیں۔\n'
        'پھر بائیں طرف منہ پھیر کر یہی کہیں۔ نماز مکمل ہو گئی۔',
    'en':
        'Turn your face to the right and say «Assalamu alaikum wa rahmatullah».\n'
        'Then turn to the left and say the same. The prayer is complete.',
    'fa':
        'نخست صورت را به راست بگردانید و «السَّلَامُ عَلَيْكُمْ وَرَحْمَةُ اللّٰهِ» بگویید.\n'
        'سپس به چپ بگردانید و همین را بگویید. نماز تمام شد.',
    'tr':
        'Önce yüzünüzü sağa çevirip «Esselâmü aleyküm ve rahmetullah» deyin.\n'
        'Sonra sola çevirip aynısını söyleyin. Namaz tamamlandı.',
  },
};
