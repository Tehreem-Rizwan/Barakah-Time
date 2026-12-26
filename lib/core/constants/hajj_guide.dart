/// Content of the Hajj guide: the rites of Hajj Tamattu' in order,
/// following the Hanafi madhab, each with what to do, how to do it and
/// its dua, in Urdu, English, Persian and Turkish.
///
/// Please have a scholar review any change to this file.
library;

class HajjStep {
  const HajjStep({
    required this.key,
    required this.what,
    required this.how,
    this.arabic,
    this.meanings = const {},
  });

  /// l10n key of the step title (e.g. `hajj_arafat`).
  final String key;

  /// What to do, by language code (ur, en, fa, tr).
  final Map<String, String> what;

  /// How to do it, one instruction per entry, by language code.
  final Map<String, List<String>> how;

  /// Dua or words said at this step, if any.
  final String? arabic;

  /// Translation of [arabic] by language code.
  final Map<String, String> meanings;
}

/// Headings in the step details, by language code.
const Map<String, String> kHajjWhatLabel = {
  'ur': 'کیا کرنا ہے',
  'en': 'What to do',
  'fa': 'چه باید کرد',
  'tr': 'Ne yapılır',
};

const Map<String, String> kHajjHowLabel = {
  'ur': 'کیسے کریں',
  'en': 'How to do it',
  'fa': 'چگونه انجام دهیم',
  'tr': 'Nasıl yapılır',
};

const Map<String, String> kHajjDuaLabel = {
  'ur': 'دعا',
  'en': 'Dua',
  'fa': 'دعا',
  'tr': 'Dua',
};

const List<HajjStep> kHajjSteps = [
  HajjStep(
    key: 'hajj_ihram',
    what: {
      'ur': 'میقات سے پہلے احرام باندھیں اور عمرہ کی نیت کریں (حجِ تمتع)۔',
      'en':
          'Before the miqat, enter Ihram and make the intention for Umrah (Hajj Tamattu‘).',
      'fa': 'پیش از میقات مُحرم شوید و نیت عمره کنید (حج تمتع).',
      'tr':
          'Mîkat sınırından önce ihrama girin ve umreye niyet edin (Temettu haccı).',
    },
    how: {
      'ur': [
        'غسل کریں (یا کم از کم وضو)، ناخن اور غیر ضروری بال صاف کر لیں۔',
        'مرد دو بغیر سلی سفید چادریں پہنیں، ایک تہبند اور ایک اوپر؛ سر کھلا رکھیں اور ایسی چپل پہنیں جس سے پاؤں کے اوپر کی ابھری ہڈی کھلی رہے۔',
        'خواتین اپنے عام باپردہ کپڑے پہنیں؛ چہرے پر کپڑا نہ لگنے دیں۔',
        'مکروہ وقت نہ ہو تو دو رکعت نفل پڑھیں۔',
        'عمرہ کی نیت کریں اور تلبیہ پڑھیں (مرد بلند آواز سے، خواتین آہستہ)۔ اب آپ احرام میں ہیں۔',
        'احرام میں منع ہے: خوشبو، بال یا ناخن کاٹنا، مرد کا سلا ہوا کپڑا پہننا یا سر ڈھانپنا، شکار، اور میاں بیوی کے تعلقات۔',
      ],
      'en': [
        'Take a bath (or at least make wudu), and trim nails and unwanted hair.',
        'Men wear two unstitched white sheets, one around the waist and one over the shoulders; the head stays uncovered, and the sandals leave the raised bone on top of the foot open.',
        'Women wear their normal modest clothes; nothing should touch the face.',
        'If it is not a disliked time, pray two rakats of nafl.',
        'Make the intention for Umrah and recite the Talbiyah (men aloud, women quietly). You are now in Ihram.',
        'Forbidden in Ihram: perfume, cutting hair or nails, stitched clothes or covering the head (men), hunting, and marital relations.',
      ],
      'fa': [
        'غسل کنید (یا دست‌کم وضو بگیرید) و ناخن و موهای زائد را کوتاه کنید.',
        'مردان دو پارچهٔ سفید دوخته‌نشده بپوشند، یکی دور کمر و یکی روی شانه‌ها؛ سر باز بماند و دمپایی استخوان برآمدهٔ روی پا را نپوشاند.',
        'بانوان لباس معمولی و پوشیدهٔ خود را بپوشند؛ چیزی به صورت نچسبد.',
        'اگر وقت مکروه نیست، دو رکعت نماز نافله بخوانید.',
        'نیت عمره کنید و تلبیه بگویید (مردان بلند، بانوان آهسته). اکنون مُحرم هستید.',
        'در احرام ممنوع است: عطر، کوتاه کردن مو یا ناخن، لباس دوخته یا پوشاندن سر (مردان)، شکار و رابطهٔ زناشویی.',
      ],
      'tr': [
        'Gusül abdesti alın (ya da en azından abdest), tırnaklarınızı ve fazla kıllarınızı temizleyin.',
        'Erkekler dikişsiz iki beyaz örtü giyer, biri bele biri omuzlara; baş açık kalır ve terlik ayağın üstündeki çıkıntılı kemiği açıkta bırakır.',
        'Kadınlar normal tesettürlü kıyafetlerini giyer; yüze bir şey değmemelidir.',
        'Kerahat vakti değilse iki rekât nafile namaz kılın.',
        'Umreye niyet edin ve telbiye getirin (erkekler sesli, kadınlar sessiz). Artık ihramlısınız.',
        'İhramda yasaktır: koku sürmek, saç veya tırnak kesmek, erkeklerin dikişli giymesi veya başını örtmesi, avlanmak ve eşler arası yakınlık.',
      ],
    },
    arabic:
        'لَبَّيْكَ اللّٰهُمَّ لَبَّيْكَ، لَبَّيْكَ لَا شَرِيكَ لَكَ لَبَّيْكَ، إِنَّ الْحَمْدَ وَالنِّعْمَةَ لَكَ وَالْمُلْكَ، لَا شَرِيكَ لَكَ',
    meanings: {
      'ur':
          'حاضر ہوں، اے اللہ! میں حاضر ہوں۔ حاضر ہوں، تیرا کوئی شریک نہیں، میں حاضر ہوں۔ بے شک تمام تعریف، نعمت اور بادشاہی تیری ہی ہے، تیرا کوئی شریک نہیں۔',
      'en':
          'Here I am, O Allah, here I am. Here I am, You have no partner, here I am. Truly all praise, blessing and sovereignty are Yours. You have no partner.',
      'fa':
          'لبیک، خدایا لبیک. لبیک، تو را شریکی نیست، لبیک. همانا ستایش و نعمت و فرمانروایی از آنِ توست؛ تو را شریکی نیست.',
      'tr':
          'Buyur Allah\'ım, buyur! Buyur, Senin hiçbir ortağın yoktur, buyur! Hamd, nimet ve mülk Senindir. Senin hiçbir ortağın yoktur.',
    },
  ),
  HajjStep(
    key: 'hajj_umrah_tawaf',
    what: {
      'ur': 'مسجد الحرام پہنچ کر خانہ کعبہ کے سات چکر لگائیں۔',
      'en': 'At Masjid al-Haram, walk seven rounds around the Kaaba.',
      'fa': 'در مسجدالحرام هفت دور گرد کعبه طواف کنید.',
      'tr': 'Mescid-i Haram\'da Kâbe\'nin etrafında yedi şavt dönün.',
    },
    how: {
      'ur': [
        'باوضو ہوں۔ مرد اوپر والی چادر دائیں بغل کے نیچے سے نکال کر بائیں کندھے پر ڈالیں (اضطباع)۔',
        'حجرِ اسود کے سامنے کھڑے ہو کر طواف کی نیت کریں، ہاتھ کانوں تک اٹھا کر «بِسْمِ اللّٰهِ، اللّٰهُ أَكْبَرُ» کہیں اور حجرِ اسود کو بوسہ دیں، یا دور سے ہتھیلیوں سے اشارہ کر کے انہیں چوم لیں (استلام)۔',
        'کعبہ کو اپنے بائیں طرف رکھ کر سات چکر لگائیں؛ ہر چکر حجرِ اسود پر ختم ہوتا ہے، ہر بار استلام کریں۔',
        'مرد پہلے تین چکروں میں کندھے ہلاتے ہوئے چھوٹے قدموں سے ذرا تیز چلیں (رمل)۔',
        'رکنِ یمانی اور حجرِ اسود کے درمیان یہ دعا پڑھیں؛ باقی وقت کوئی بھی دعا یا ذکر کریں۔',
        'طواف کے بعد دونوں کندھے ڈھانپ لیں، مقامِ ابراہیم کے پیچھے (یا مسجد میں کہیں بھی) دو رکعت واجب الطواف پڑھیں، پھر زمزم پئیں۔',
      ],
      'en': [
        'Be in wudu. Men pass the upper sheet under the right armpit and over the left shoulder (idtiba‘).',
        'Stand facing the Black Stone, make the intention for tawaf, raise your hands to the ears saying «Bismillah, Allahu Akbar», and kiss the Black Stone, or point your palms at it from a distance and kiss them (istilam).',
        'Keeping the Kaaba on your left, walk seven rounds; each round ends at the Black Stone, with istilam each time.',
        'In the first three rounds men walk briskly with short steps, moving the shoulders (raml).',
        'Between the Yemeni Corner and the Black Stone recite this dua; at other times make any dua or dhikr.',
        'After tawaf cover both shoulders, pray two rakats behind Maqam Ibrahim (or anywhere in the mosque), then drink Zamzam.',
      ],
      'fa': [
        'با وضو باشید. مردان پارچهٔ بالایی را از زیر بغل راست گذرانده روی شانهٔ چپ بیندازند (اضطباع).',
        'روبه‌روی حجرالاسود نیت طواف کنید، دست‌ها را تا گوش بالا برده «بِسْمِ اللّٰهِ، اللّٰهُ أَكْبَرُ» بگویید و حجرالاسود را ببوسید، یا از دور با کف دست اشاره کرده آن را ببوسید (استلام).',
        'کعبه را سمت چپ خود نگه دارید و هفت دور بزنید؛ هر دور در حجرالاسود تمام می‌شود و هر بار استلام کنید.',
        'مردان در سه دور اول با گام‌های کوتاه و تند و تکان دادن شانه‌ها راه بروند (رَمَل).',
        'میان رکن یمانی و حجرالاسود این دعا را بخوانید؛ در بقیهٔ وقت هر دعا یا ذکری.',
        'پس از طواف هر دو شانه را بپوشانید، پشت مقام ابراهیم (یا هر جای مسجد) دو رکعت نماز طواف بخوانید و سپس زمزم بنوشید.',
      ],
      'tr': [
        'Abdestli olun. Erkekler üst örtüyü sağ koltuk altından geçirip sol omza atar (ıztıbâ).',
        'Hacerülesved\'in karşısında tavafa niyet edin, ellerinizi kulak hizasına kaldırıp «Bismillâhi Allahu Ekber» deyin ve Hacerülesved\'i öpün ya da uzaktan avuçlarınızla işaret edip onları öpün (istilam).',
        'Kâbe\'yi solunuza alarak yedi şavt dönün; her şavt Hacerülesved\'de biter, her seferinde istilam yapın.',
        'Erkekler ilk üç şavtta kısa adımlarla, omuzlarını silkerek hızlı yürür (remel).',
        'Rükn-i Yemânî ile Hacerülesved arasında bu duayı okuyun; diğer zamanlarda dilediğiniz dua ve zikri yapın.',
        'Tavaftan sonra iki omzunuzu örtün, Makam-ı İbrâhim\'in arkasında (ya da mescidin herhangi bir yerinde) iki rekât tavaf namazı kılın, sonra zemzem için.',
      ],
    },
    arabic:
        'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ',
    meanings: {
      'ur':
          'اے ہمارے رب! ہمیں دنیا میں بھلائی دے اور آخرت میں بھلائی دے اور ہمیں آگ کے عذاب سے بچا۔',
      'en':
          'Our Lord, give us good in this world and good in the Hereafter, and protect us from the punishment of the Fire.',
      'fa':
          'پروردگارا، در دنیا به ما نیکی و در آخرت نیز نیکی عطا کن و ما را از عذاب آتش نگاه دار.',
      'tr':
          'Rabbimiz! Bize dünyada da iyilik ver, ahirette de iyilik ver ve bizi ateş azabından koru.',
    },
  ),
  HajjStep(
    key: 'hajj_umrah_sai',
    what: {
      'ur':
          'صفا اور مروہ کے درمیان سات چکر لگائیں، پھر بال منڈوا کر یا کٹوا کر عمرہ مکمل کریں۔',
      'en':
          'Walk seven times between Safa and Marwah, then complete the Umrah by shaving or cutting the hair.',
      'fa':
          'هفت بار میان صفا و مروه سعی کنید، سپس با تراشیدن یا کوتاه کردن مو عمره را تمام کنید.',
      'tr':
          'Safa ile Merve arasında yedi kez sa\'y yapın, sonra saçları tıraş ettirip ya da kısaltıp umreyi tamamlayın.',
    },
    how: {
      'ur': [
        'صفا پر چڑھ کر کعبہ کی طرف منہ کریں، دعا کی طرح ہاتھ اٹھا کر تکبیر کہیں اور دعا کریں۔',
        'صفا سے مروہ تک ایک چکر ہے، مروہ سے صفا تک دوسرا؛ ساتواں چکر مروہ پر ختم ہوتا ہے۔',
        'سبز روشنیوں کے درمیان مرد ذرا دوڑ کر چلیں، خواتین عام رفتار سے چلیں۔',
        'سعی کے بعد مرد سر منڈوائیں (افضل) یا کم از کم چوتھائی سر کے بال ایک پور کے برابر کٹوائیں؛ خواتین بالوں کے سرے سے ایک پور کے برابر کاٹیں۔',
        'عمرہ مکمل ہو گیا۔ احرام کھول دیں اور 8 ذوالحجہ تک عام حالت میں رہیں۔',
      ],
      'en': [
        'Climb Safa, face the Kaaba, raise your hands as in dua, say takbir and make dua.',
        'Safa to Marwah is one round, Marwah to Safa the second; the seventh round ends at Marwah.',
        'Between the green lights men walk fast (a light jog); women walk normally.',
        'After Sa‘i men shave the head (best) or cut at least a quarter of the head’s hair by a fingertip’s length; women cut a fingertip’s length from the ends of their hair.',
        'The Umrah is complete. Leave Ihram and live normally until 8 Dhul-Hijjah.',
      ],
      'fa': [
        'بر صفا بالا روید، رو به کعبه کنید، دست‌ها را مانند دعا بالا برده تکبیر بگویید و دعا کنید.',
        'از صفا تا مروه یک شوط است و از مروه تا صفا شوط دوم؛ شوط هفتم در مروه تمام می‌شود.',
        'میان چراغ‌های سبز مردان تندتر (نیمه‌دویدن) بروند؛ بانوان عادی راه بروند.',
        'پس از سعی مردان سر را بتراشند (بهتر) یا دست‌کم یک‌چهارم موی سر را به اندازهٔ یک بند انگشت کوتاه کنند؛ بانوان به اندازهٔ یک بند انگشت از سر موها کوتاه کنند.',
        'عمره تمام شد. از احرام خارج شوید و تا ۸ ذی‌الحجه به حالت عادی باشید.',
      ],
      'tr': [
        'Safa\'ya çıkın, Kâbe\'ye dönün, ellerinizi dua eder gibi kaldırıp tekbir getirin ve dua edin.',
        'Safa\'dan Merve\'ye bir şavt, Merve\'den Safa\'ya ikinci şavttır; yedinci şavt Merve\'de biter.',
        'Yeşil ışıklar arasında erkekler hafifçe koşar; kadınlar normal yürür.',
        'Sa\'yden sonra erkekler başını tıraş eder (efdal) ya da başın en az dörtte birindeki saçı bir parmak boğumu kadar kısaltır; kadınlar saç uçlarından bir parmak boğumu kadar keser.',
        'Umre tamamlandı. İhramdan çıkın ve 8 Zilhicceye kadar normal hâlinizde kalın.',
      ],
    },
    arabic: 'إِنَّ الصَّفَا وَالْمَرْوَةَ مِنْ شَعَائِرِ اللّٰهِ',
    meanings: {
      'ur': 'بے شک صفا اور مروہ اللہ کی نشانیوں میں سے ہیں۔',
      'en': 'Indeed, Safa and Marwah are among the symbols of Allah.',
      'fa': 'همانا صفا و مروه از نشانه‌های خداست.',
      'tr': 'Şüphesiz Safa ile Merve Allah\'ın nişanelerindendir.',
    },
  ),
  HajjStep(
    key: 'hajj_mina',
    what: {
      'ur': '8 ذوالحجہ کو حج کا احرام باندھ کر منیٰ جائیں۔',
      'en': 'On 8 Dhul-Hijjah, enter Ihram for Hajj and go to Mina.',
      'fa': 'در ۸ ذی‌الحجه برای حج مُحرم شوید و به منا بروید.',
      'tr': '8 Zilhiccede hac için ihrama girin ve Mina\'ya gidin.',
    },
    how: {
      'ur': [
        'مکہ میں اپنی رہائش (یا مسجد الحرام) سے پہلے کی طرح غسل کر کے احرام باندھیں اور دو رکعت نفل پڑھیں۔',
        'حج کی نیت کریں اور تلبیہ پڑھیں۔',
        'منیٰ پہنچ کر 8 ذوالحجہ کی ظہر سے 9 ذوالحجہ کی فجر تک پانچوں نمازیں وہیں پڑھیں۔',
        'وقت زیادہ سے زیادہ تلبیہ، ذکر، تلاوت اور دعا میں گزاریں۔',
      ],
      'en': [
        'From your residence in Makkah (or Masjid al-Haram), take a bath, put on Ihram as before and pray two rakats of nafl.',
        'Make the intention for Hajj and recite the Talbiyah.',
        'In Mina pray all five prayers there, from Zuhr on the 8th to Fajr on the 9th.',
        'Spend the time in Talbiyah, dhikr, Quran and dua as much as you can.',
      ],
      'fa': [
        'از محل اقامت خود در مکه (یا مسجدالحرام) مانند قبل غسل کنید، احرام ببندید و دو رکعت نافله بخوانید.',
        'نیت حج کنید و تلبیه بگویید.',
        'در منا پنج نماز را از ظهر هشتم تا صبح نهم همان‌جا بخوانید.',
        'وقت را تا می‌توانید به تلبیه، ذکر، تلاوت و دعا بگذرانید.',
      ],
      'tr': [
        'Mekke\'deki kaldığınız yerden (ya da Mescid-i Haram\'dan) önceki gibi gusledip ihrama girin ve iki rekât nafile kılın.',
        'Hacca niyet edin ve telbiye getirin.',
        'Mina\'da 8\'inin öğle namazından 9\'unun sabah namazına kadar beş vakti orada kılın.',
        'Vaktinizi olabildiğince telbiye, zikir, Kur\'an ve duayla geçirin.',
      ],
    },
    arabic:
        'لَبَّيْكَ اللّٰهُمَّ لَبَّيْكَ، لَبَّيْكَ لَا شَرِيكَ لَكَ لَبَّيْكَ، إِنَّ الْحَمْدَ وَالنِّعْمَةَ لَكَ وَالْمُلْكَ، لَا شَرِيكَ لَكَ',
    meanings: {
      'ur':
          'حاضر ہوں، اے اللہ! میں حاضر ہوں۔ حاضر ہوں، تیرا کوئی شریک نہیں، میں حاضر ہوں۔ بے شک تمام تعریف، نعمت اور بادشاہی تیری ہی ہے، تیرا کوئی شریک نہیں۔',
      'en':
          'Here I am, O Allah, here I am. Here I am, You have no partner, here I am. Truly all praise, blessing and sovereignty are Yours. You have no partner.',
      'fa':
          'لبیک، خدایا لبیک. لبیک، تو را شریکی نیست، لبیک. همانا ستایش و نعمت و فرمانروایی از آنِ توست؛ تو را شریکی نیست.',
      'tr':
          'Buyur Allah\'ım, buyur! Buyur, Senin hiçbir ortağın yoktur, buyur! Hamd, nimet ve mülk Senindir. Senin hiçbir ortağın yoktur.',
    },
  ),
  HajjStep(
    key: 'hajj_arafat',
    what: {
      'ur':
          '9 ذوالحجہ کو عرفات میں ٹھہرنا (وقوفِ عرفہ) حج کا سب سے بڑا رکن ہے؛ اس کے بغیر حج نہیں ہوتا۔',
      'en':
          'Standing at Arafat on 9 Dhul-Hijjah (wuquf) is the greatest pillar of Hajj; without it there is no Hajj.',
      'fa':
          'وقوف در عرفات در ۹ ذی‌الحجه بزرگ‌ترین رکن حج است؛ بدون آن حجی نیست.',
      'tr':
          '9 Zilhiccede Arafat\'ta vakfe haccın en büyük rüknüdür; o olmadan hac olmaz.',
    },
    how: {
      'ur': [
        'فجر کے بعد منیٰ سے عرفات روانہ ہوں اور تلبیہ پڑھتے رہیں۔',
        'زوال (دوپہر) سے غروبِ آفتاب تک عرفات کی حدود کے اندر رہیں؛ حدود کے نشان دیکھ لیں۔',
        'ظہر اور عصر: مسجدِ نمرہ میں امامِ حج کے ساتھ ہوں تو دونوں ظہر کے وقت اکٹھی پڑھیں، ورنہ اپنے خیمے میں ہر نماز اپنے وقت پر پڑھیں۔',
        'قبلہ رخ ہو کر دعا، استغفار، تلبیہ اور ذکر میں وقت گزاریں؛ یہ کلمہ کثرت سے پڑھیں۔',
        'غروبِ آفتاب سے پہلے عرفات سے نہ نکلیں، اور مغرب یہاں نہ پڑھیں۔',
      ],
      'en': [
        'After Fajr leave Mina for Arafat, reciting the Talbiyah.',
        'From zawal (midday) until sunset stay inside the boundaries of Arafat; check the boundary signs.',
        'Zuhr and Asr: if you are with the imam of Hajj at Masjid Namirah, pray both together at Zuhr time; otherwise, in your tent, pray each at its own time.',
        'Facing the Qibla, spend the time in dua, istighfar, Talbiyah and dhikr; recite these words often.',
        'Do not leave Arafat before sunset, and do not pray Maghrib here.',
      ],
      'fa': [
        'پس از نماز صبح با گفتن تلبیه از منا به عرفات بروید.',
        'از زوال (ظهر) تا غروب آفتاب در محدودهٔ عرفات بمانید؛ تابلوهای مرز را ببینید.',
        'ظهر و عصر: اگر در مسجد نَمِره همراه امام حج هستید هر دو را در وقت ظهر با هم بخوانید؛ وگرنه در چادر خود هر نماز را در وقت خودش بخوانید.',
        'رو به قبله وقت را به دعا، استغفار، تلبیه و ذکر بگذرانید؛ این کلمات را بسیار بگویید.',
        'پیش از غروب آفتاب از عرفات خارج نشوید و نماز مغرب را این‌جا نخوانید.',
      ],
      'tr': [
        'Sabah namazından sonra telbiye getirerek Mina\'dan Arafat\'a gidin.',
        'Zevalden (öğle) gün batımına kadar Arafat sınırları içinde kalın; sınır levhalarına dikkat edin.',
        'Öğle ve ikindi: Nemire Mescidi\'nde hac imamıyla birlikteyseniz ikisini öğle vaktinde birlikte kılın; değilse çadırınızda her birini kendi vaktinde kılın.',
        'Kıbleye dönerek vaktinizi dua, istiğfar, telbiye ve zikirle geçirin; bu sözleri çokça söyleyin.',
        'Gün batmadan Arafat\'tan ayrılmayın ve akşam namazını burada kılmayın.',
      ],
    },
    arabic:
        'لَا إِلٰهَ إِلَّا اللّٰهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ، وَهُوَ عَلٰى كُلِّ شَيْءٍ قَدِيرٌ',
    meanings: {
      'ur':
          'اللہ کے سوا کوئی معبود نہیں، وہ اکیلا ہے، اس کا کوئی شریک نہیں، اسی کی بادشاہی ہے اور اسی کے لیے تمام تعریف ہے، اور وہ ہر چیز پر قادر ہے۔',
      'en':
          'There is no god but Allah alone, with no partner. His is the dominion and His is the praise, and He has power over all things.',
      'fa':
          'معبودی جز خدای یگانه نیست، شریکی ندارد؛ فرمانروایی و ستایش از آنِ اوست و او بر هر چیزی تواناست.',
      'tr':
          'Allah\'tan başka ilah yoktur; O tektir, ortağı yoktur. Mülk O\'nundur, hamd O\'nadır ve O her şeye kadirdir.',
    },
  ),
  HajjStep(
    key: 'hajj_muzdalifah',
    what: {
      'ur': 'غروب کے بعد مزدلفہ جائیں، رات وہیں گزاریں اور کنکریاں چن لیں۔',
      'en':
          'After sunset go to Muzdalifah, spend the night there and collect pebbles.',
      'fa':
          'پس از غروب به مزدلفه بروید، شب را آن‌جا بگذرانید و سنگریزه جمع کنید.',
      'tr':
          'Gün battıktan sonra Müzdelife\'ye gidin, geceyi orada geçirin ve taş toplayın.',
    },
    how: {
      'ur': [
        'مزدلفہ پہنچ کر مغرب اور عشاء دونوں عشاء کے وقت میں ایک اذان اور ایک اقامت سے اکٹھی پڑھیں۔',
        'رات کھلے آسمان تلے گزاریں؛ یہ بڑی فضیلت والی رات ہے۔',
        'فجر اول وقت میں پڑھ کر طلوعِ آفتاب سے کچھ پہلے تک قبلہ رخ کھڑے ہو کر دعا کریں (وقوفِ مزدلفہ، واجب)۔',
        'چنے کے دانے کے برابر کنکریاں چن لیں: کم از کم 49، احتیاطاً 70۔',
        'طلوعِ آفتاب سے پہلے منیٰ روانہ ہو جائیں۔',
      ],
      'en': [
        'At Muzdalifah pray Maghrib and Isha together at Isha time, with one adhan and one iqamah.',
        'Spend the night under the open sky; it is a night of great virtue.',
        'Pray Fajr early, then stand facing the Qibla making dua until shortly before sunrise (wuquf of Muzdalifah, wajib).',
        'Collect pebbles the size of a chickpea: at least 49, 70 to be safe.',
        'Leave for Mina before sunrise.',
      ],
      'fa': [
        'در مزدلفه نماز مغرب و عشا را با هم در وقت عشا با یک اذان و یک اقامه بخوانید.',
        'شب را زیر آسمان باز بگذرانید؛ شبی بسیار با فضیلت است.',
        'نماز صبح را اول وقت بخوانید و تا کمی پیش از طلوع آفتاب رو به قبله ایستاده دعا کنید (وقوف مزدلفه، واجب).',
        'سنگریزه‌هایی به اندازهٔ نخود جمع کنید: دست‌کم ۴۹ و برای احتیاط ۷۰.',
        'پیش از طلوع آفتاب به سوی منا حرکت کنید.',
      ],
      'tr': [
        'Müzdelife\'de akşam ve yatsıyı yatsı vaktinde bir ezan ve bir kametle birlikte kılın.',
        'Geceyi açık gökyüzü altında geçirin; çok faziletli bir gecedir.',
        'Sabah namazını erken kılın ve güneş doğmadan biraz öncesine kadar kıbleye dönüp ayakta dua edin (Müzdelife vakfesi, vacip).',
        'Nohut büyüklüğünde taş toplayın: en az 49, ihtiyaten 70.',
        'Güneş doğmadan Mina\'ya hareket edin.',
      ],
    },
  ),
  HajjStep(
    key: 'hajj_rami_aqabah',
    what: {
      'ur': '10 ذوالحجہ کو صرف بڑے جمرہ (جمرۂ عقبہ) کو سات کنکریاں ماریں۔',
      'en':
          'On 10 Dhul-Hijjah throw seven pebbles at the big Jamrah (Jamrat al-Aqabah) only.',
      'fa': 'در ۱۰ ذی‌الحجه فقط به جمرهٔ بزرگ (جمرهٔ عقبه) هفت سنگریزه بزنید.',
      'tr':
          '10 Zilhiccede yalnızca büyük cemreye (Akabe Cemresi) yedi taş atın.',
    },
    how: {
      'ur': [
        'پہلی کنکری مارتے ہی تلبیہ پڑھنا بند کر دیں۔',
        'جمرہ سے کچھ فاصلے پر کھڑے ہو کر سات کنکریاں ایک ایک کر کے ماریں، ہر کنکری پر یہ کلمہ کہیں۔',
        'کنکری ستون کے گرد بنے حوض میں گرنی چاہیے۔',
        'سنت وقت طلوعِ آفتاب سے زوال تک ہے؛ رش ہو تو بعد میں بھی جائز ہے۔',
        'اس رمی کے بعد دعا کے لیے نہ رکیں۔',
      ],
      'en': [
        'Stop reciting the Talbiyah with the first pebble.',
        'Standing a little away from the Jamrah, throw the seven pebbles one by one, saying these words with each.',
        'Each pebble must fall into the basin around the pillar.',
        'The sunnah time is from sunrise to zawal; if it is crowded, later is also allowed.',
        'Do not stop for dua after this rami.',
      ],
      'fa': [
        'با زدن نخستین سنگ تلبیه را قطع کنید.',
        'کمی دورتر از جمره بایستید و هفت سنگ را یکی‌یکی بزنید و با هر سنگ این کلمات را بگویید.',
        'سنگ باید در حوضچهٔ اطراف ستون بیفتد.',
        'وقت سنت از طلوع آفتاب تا زوال است؛ اگر شلوغ باشد بعد از آن هم جایز است.',
        'پس از این رمی برای دعا نایستید.',
      ],
      'tr': [
        'İlk taşla birlikte telbiyeyi bırakın.',
        'Cemreden biraz uzakta durarak yedi taşı tek tek atın ve her taşta bu sözleri söyleyin.',
        'Taş, sütunun etrafındaki havuza düşmelidir.',
        'Sünnet vakit güneşin doğuşundan zevale kadardır; kalabalık varsa sonrası da caizdir.',
        'Bu atıştan sonra dua için durmayın.',
      ],
    },
    arabic: 'بِسْمِ اللّٰهِ، اللّٰهُ أَكْبَرُ',
    meanings: {
      'ur': 'اللہ کے نام سے، اللہ سب سے بڑا ہے۔',
      'en': 'In the name of Allah, Allah is the Greatest.',
      'fa': 'به نام خدا، خدا بزرگ‌تر است.',
      'tr': 'Allah\'ın adıyla, Allah en büyüktür.',
    },
  ),
  HajjStep(
    key: 'hajj_qurbani',
    what: {
      'ur': 'رمی کے بعد قربانی کریں؛ حجِ تمتع یا قران کرنے والے پر یہ واجب ہے۔',
      'en':
          'After the rami, offer the sacrifice; it is wajib for those doing Hajj Tamattu‘ or Qiran.',
      'fa':
          'پس از رمی قربانی کنید؛ برای کسی که حج تمتع یا قِران به‌جا می‌آورد واجب است.',
      'tr':
          'Şeytan taşlamadan sonra kurban kesin; temettu veya kıran haccı yapana vaciptir.',
    },
    how: {
      'ur': [
        'حنفی مسلک میں یہ ترتیب واجب ہے: پہلے رمی، پھر قربانی، پھر حلق۔',
        'زیادہ تر حاجی بینک یا کسی قابلِ اعتماد ادارے کے ذریعے قربانی کراتے ہیں؛ بال منڈوانے سے پہلے قربانی ہو جانے کی تصدیق کا انتظار کریں۔',
        'قربانی 10، 11 یا 12 ذوالحجہ کو ہو سکتی ہے۔',
      ],
      'en': [
        'In the Hanafi madhab this order is wajib: first rami, then the sacrifice, then halq.',
        'Most pilgrims arrange it through a bank or a trusted organisation; wait for confirmation that it is done before shaving.',
        'The sacrifice can be on the 10th, 11th or 12th of Dhul-Hijjah.',
      ],
      'fa': [
        'در مذهب حنفی این ترتیب واجب است: اول رمی، سپس قربانی، سپس حلق.',
        'بیشتر حاجیان آن را از طریق بانک یا مؤسسه‌ای مطمئن انجام می‌دهند؛ پیش از تراشیدن سر منتظر تأیید انجام قربانی بمانید.',
        'قربانی در روز ۱۰، ۱۱ یا ۱۲ ذی‌الحجه جایز است.',
      ],
      'tr': [
        'Hanefî mezhebinde bu sıra vaciptir: önce taşlama, sonra kurban, sonra tıraş.',
        'Hacıların çoğu kurbanı bir banka veya güvenilir bir kurum aracılığıyla kestirir; tıraştan önce kesildiğinin teyidini bekleyin.',
        'Kurban Zilhiccenin 10, 11 veya 12. günü kesilebilir.',
      ],
    },
  ),
  HajjStep(
    key: 'hajj_halq',
    what: {
      'ur': 'قربانی کے بعد سر منڈوائیں یا بال کٹوائیں۔',
      'en': 'After the sacrifice, shave the head or cut the hair.',
      'fa': 'پس از قربانی سر را بتراشید یا مو را کوتاه کنید.',
      'tr': 'Kurbandan sonra başınızı tıraş ettirin ya da saçınızı kısaltın.',
    },
    how: {
      'ur': [
        'مرد پورا سر منڈوائیں (افضل) یا کم از کم چوتھائی سر کے بال ایک پور کے برابر کٹوائیں۔',
        'خواتین بالوں کے سرے سے ایک پور کے برابر کاٹیں؛ سر نہ منڈوائیں۔',
        'اس کے بعد احرام کی تمام پابندیاں ختم ہو جاتی ہیں سوائے میاں بیوی کے تعلقات کے؛ وہ طوافِ زیارت کے بعد حلال ہوتے ہیں۔',
      ],
      'en': [
        'Men shave the whole head (best) or cut at least a quarter of the head’s hair by a fingertip’s length.',
        'Women cut a fingertip’s length from the ends of their hair; they do not shave.',
        'After this all Ihram restrictions end except marital relations, which become allowed after Tawaf al-Ifadah.',
      ],
      'fa': [
        'مردان تمام سر را بتراشند (بهتر) یا دست‌کم یک‌چهارم موی سر را به اندازهٔ یک بند انگشت کوتاه کنند.',
        'بانوان به اندازهٔ یک بند انگشت از سر موها کوتاه کنند؛ سر را نتراشند.',
        'پس از آن همهٔ محدودیت‌های احرام برداشته می‌شود جز رابطهٔ زناشویی که پس از طواف افاضه حلال می‌شود.',
      ],
      'tr': [
        'Erkekler başın tamamını tıraş eder (efdal) ya da başın en az dörtte birindeki saçı bir parmak boğumu kadar kısaltır.',
        'Kadınlar saç uçlarından bir parmak boğumu kadar keser; başlarını tıraş etmezler.',
        'Bundan sonra eşler arası yakınlık dışında ihram yasakları sona erer; o da Ziyaret Tavafından sonra helal olur.',
      ],
    },
  ),
  HajjStep(
    key: 'hajj_ifadah',
    what: {
      'ur': 'مکہ جا کر طوافِ زیارت (فرض) کریں اور حج کی سعی کریں۔',
      'en':
          'Go to Makkah and perform Tawaf al-Ifadah (fard) and the Sa‘i of Hajj.',
      'fa': 'به مکه بروید و طواف افاضه (فرض) و سعی حج را به‌جا آورید.',
      'tr': 'Mekke\'ye gidip Ziyaret Tavafını (farz) ve haccın sa\'yini yapın.',
    },
    how: {
      'ur': [
        '10 ذوالحجہ کو، یا زیادہ سے زیادہ 12 ذوالحجہ کے غروب سے پہلے، طوافِ زیارت کریں۔',
        'طریقہ وہی ہے جو عمرہ کے طواف کا تھا: حجرِ اسود سے شروع کر کے سات چکر، پھر دو رکعت اور زمزم۔ احرام اتار چکے ہوں تو اضطباع نہیں ہوگا۔',
        'پھر صفا اور مروہ کے درمیان حج کی سعی کریں (سات چکر)۔',
        'طوافِ زیارت کے بعد میاں بیوی کے تعلقات بھی حلال ہو جاتے ہیں۔',
        'رات گزارنے کے لیے منیٰ واپس آ جائیں۔',
      ],
      'en': [
        'Do Tawaf al-Ifadah on the 10th, or at the latest before sunset on 12 Dhul-Hijjah.',
        'It is done like the Umrah tawaf: seven rounds starting at the Black Stone, then two rakats and Zamzam. If you have left Ihram, there is no idtiba‘.',
        'Then perform the Sa‘i of Hajj between Safa and Marwah (seven rounds).',
        'After Tawaf al-Ifadah marital relations also become allowed.',
        'Return to Mina to spend the night.',
      ],
      'fa': [
        'طواف افاضه را در روز دهم یا حداکثر پیش از غروب ۱۲ ذی‌الحجه انجام دهید.',
        'روش آن مانند طواف عمره است: هفت دور از حجرالاسود، سپس دو رکعت و زمزم. اگر از احرام خارج شده‌اید اضطباع ندارد.',
        'سپس سعی حج را میان صفا و مروه انجام دهید (هفت شوط).',
        'پس از طواف افاضه رابطهٔ زناشویی نیز حلال می‌شود.',
        'برای گذراندن شب به منا بازگردید.',
      ],
      'tr': [
        'Ziyaret Tavafını 10\'unda, en geç 12 Zilhiccede gün batmadan yapın.',
        'Umre tavafı gibi yapılır: Hacerülesvedden başlayarak yedi şavt, sonra iki rekât ve zemzem. İhramdan çıktıysanız ıztıbâ yapılmaz.',
        'Sonra Safa ile Merve arasında haccın sa\'yini yapın (yedi şavt).',
        'Ziyaret Tavafından sonra eşler arası yakınlık da helal olur.',
        'Geceyi geçirmek için Mina\'ya dönün.',
      ],
    },
    arabic:
        'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ',
    meanings: {
      'ur':
          'اے ہمارے رب! ہمیں دنیا میں بھلائی دے اور آخرت میں بھلائی دے اور ہمیں آگ کے عذاب سے بچا۔',
      'en':
          'Our Lord, give us good in this world and good in the Hereafter, and protect us from the punishment of the Fire.',
      'fa':
          'پروردگارا، در دنیا به ما نیکی و در آخرت نیز نیکی عطا کن و ما را از عذاب آتش نگاه دار.',
      'tr':
          'Rabbimiz! Bize dünyada da iyilik ver, ahirette de iyilik ver ve bizi ateş azabından koru.',
    },
  ),
  HajjStep(
    key: 'hajj_mina_days',
    what: {
      'ur':
          '11 اور 12 ذوالحجہ کو منیٰ میں رہیں اور روزانہ تینوں جمرات کو کنکریاں ماریں۔',
      'en':
          'On the 11th and 12th stay in Mina and stone all three Jamarat each day.',
      'fa': 'در روزهای ۱۱ و ۱۲ در منا بمانید و هر روز هر سه جمره را رمی کنید.',
      'tr':
          '11 ve 12\'sinde Mina\'da kalın ve her gün üç cemrenin hepsini taşlayın.',
    },
    how: {
      'ur': [
        'ہر دن زوال (ظہر کے وقت) کے بعد رمی کریں؛ زوال سے پہلے جائز نہیں۔',
        'ترتیب: پہلے چھوٹا جمرہ (اولیٰ)، پھر درمیانہ (وسطیٰ)، پھر بڑا (عقبہ)؛ ہر ایک کو سات کنکریاں، ہر کنکری پر یہ کلمہ۔',
        'پہلے اور دوسرے جمرہ کے بعد ایک طرف ہٹ کر قبلہ رخ دعا کریں؛ تیسرے کے بعد نہ رکیں۔',
        'راتیں منیٰ میں گزاریں۔ 12 کو رمی کے بعد غروب سے پہلے منیٰ چھوڑ سکتے ہیں؛ اگر 13 کی صبح صادق منیٰ میں ہوئی تو 13 کی رمی بھی کرنی ہوگی۔',
      ],
      'en': [
        'Each day do the rami after zawal (Zuhr time); before zawal it is not valid.',
        'Order: first the small Jamrah (Ula), then the middle (Wusta), then the big one (Aqabah); seven pebbles at each, saying these words with every pebble.',
        'After the first and second Jamrah step aside and make dua facing the Qibla; do not stop after the third.',
        'Spend the nights in Mina. On the 12th you may leave Mina after the rami, before sunset; if dawn of the 13th finds you in Mina, the rami of the 13th is also required.',
      ],
      'fa': [
        'هر روز پس از زوال (وقت ظهر) رمی کنید؛ پیش از زوال صحیح نیست.',
        'ترتیب: اول جمرهٔ کوچک (اولی)، سپس میانه (وسطی)، سپس بزرگ (عقبه)؛ به هر کدام هفت سنگ و با هر سنگ این کلمات.',
        'پس از جمرهٔ اول و دوم کنار رفته رو به قبله دعا کنید؛ پس از سومی نایستید.',
        'شب‌ها را در منا بگذرانید. روز دوازدهم پس از رمی و پیش از غروب می‌توانید منا را ترک کنید؛ اگر سپیده‌دم سیزدهم در منا باشید رمی روز سیزدهم هم لازم است.',
      ],
      'tr': [
        'Her gün taşlamayı zevalden (öğle vakti) sonra yapın; zevalden önce geçerli değildir.',
        'Sıra: önce küçük cemre (Ûlâ), sonra orta (Vustâ), sonra büyük (Akabe); her birine yedi taş, her taşta bu sözler.',
        'Birinci ve ikinci cemreden sonra kenara çekilip kıbleye dönerek dua edin; üçüncüden sonra durmayın.',
        'Geceleri Mina\'da geçirin. 12\'sinde taşlamadan sonra gün batmadan Mina\'dan ayrılabilirsiniz; 13\'ünün sabahı Mina\'da olursanız 13\'ünün taşlaması da gerekir.',
      ],
    },
    arabic: 'بِسْمِ اللّٰهِ، اللّٰهُ أَكْبَرُ',
    meanings: {
      'ur': 'اللہ کے نام سے، اللہ سب سے بڑا ہے۔',
      'en': 'In the name of Allah, Allah is the Greatest.',
      'fa': 'به نام خدا، خدا بزرگ‌تر است.',
      'tr': 'Allah\'ın adıyla, Allah en büyüktür.',
    },
  ),
  HajjStep(
    key: 'hajj_wada',
    what: {
      'ur':
          'مکہ سے روانگی سے پہلے آخری طواف کریں؛ حنفی مسلک میں باہر سے آنے والوں پر یہ واجب ہے۔',
      'en':
          'Before leaving Makkah, perform a last tawaf; in the Hanafi madhab it is wajib for those who came from outside.',
      'fa':
          'پیش از ترک مکه طواف آخر را به‌جا آورید؛ در مذهب حنفی بر کسانی که از بیرون آمده‌اند واجب است.',
      'tr':
          'Mekke\'den ayrılmadan önce son bir tavaf yapın; Hanefî mezhebinde dışarıdan gelenlere vaciptir.',
    },
    how: {
      'ur': [
        'یہ عام طواف کی طرح سات چکر ہیں، بغیر اضطباع اور رمل کے؛ پھر دو رکعت اور زمزم۔',
        'خوب دعا کریں؛ ممکن ہو تو ملتزم پر دعا کریں۔',
        'حیض یا نفاس والی خواتین پر طوافِ وداع معاف ہے۔',
        'آپ کا حج مکمل ہو گیا۔ اللہ قبول فرمائے۔',
      ],
      'en': [
        'It is seven rounds like a normal tawaf, without idtiba‘ or raml; then two rakats and Zamzam.',
        'Make plenty of dua; at the Multazam if you can.',
        'Women in menstruation or postnatal bleeding are excused from the Farewell Tawaf.',
        'Your Hajj is complete. May Allah accept it.',
      ],
      'fa': [
        'مانند طواف معمولی هفت دور است، بدون اضطباع و رَمَل؛ سپس دو رکعت و زمزم.',
        'بسیار دعا کنید؛ اگر ممکن است در مُلتَزَم.',
        'بانوان در حال حیض یا نفاس از طواف وداع معاف‌اند.',
        'حج شما تمام شد. خداوند بپذیرد.',
      ],
      'tr': [
        'Normal tavaf gibi yedi şavttır, ıztıbâ ve remel yapılmaz; sonra iki rekât ve zemzem.',
        'Çokça dua edin; mümkünse Mültezem\'de.',
        'Hayız veya lohusa hâlindeki kadınlar Veda Tavafından muaftır.',
        'Haccınız tamamlandı. Allah kabul etsin.',
      ],
    },
  ),
];
