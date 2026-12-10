/// A script for the Arabic text (QRN-16). The default is bundled; the
/// others are open-source (OFL) fonts the user downloads in the app.
class QuranFont {
  final String key;
  final String name;

  /// One line on the style, for learners choosing a script.
  final String style;

  /// The registered font family.
  final String family;

  /// Where to download it; null for the bundled default.
  final Uri? url;

  /// A plain text face: Quranic marks it lacks come from the default.
  final bool simplified;

  const QuranFont({
    required this.key,
    required this.name,
    required this.style,
    required this.family,
    this.url,
    this.simplified = false,
  });

  bool get bundled => url == null;

  static const _google = 'https://cdn.jsdelivr.net/gh/google/fonts@main/ofl/';
  static const _rastikerdar = 'https://cdn.jsdelivr.net/gh/rastikerdar/';

  static final all = <QuranFont>[
    const QuranFont(
      key: 'amiri_quran',
      name: 'امیری قرآن',
      style: 'نسخ قرآنی با همهٔ نشانه‌ها (پیش‌فرض)',
      family: 'AmiriQuran',
    ),
    QuranFont(
      key: 'scheherazade',
      name: 'شهرزاد',
      style: 'نسخ درشت و روشن، مناسب مبتدی',
      family: 'QuranScheherazade',
      url: Uri.parse('${_google}scheherazadenew/ScheherazadeNew-Regular.ttf'),
    ),
    QuranFont(
      key: 'lateef',
      name: 'لطیف',
      style: 'نستعلیق‌گونهٔ خوانا با فاصلهٔ باز',
      family: 'QuranLateef',
      url: Uri.parse('${_google}lateef/Lateef-Regular.ttf'),
    ),
    QuranFont(
      key: 'noto_naskh',
      name: 'نوتو نسخ',
      style: 'نسخ امروزی و ساده',
      family: 'QuranNotoNaskh',
      url: Uri.parse('${_google}notonaskharabic/NotoNaskhArabic%5Bwght%5D.ttf'),
    ),
    QuranFont(
      key: 'vazirmatn',
      name: 'وزیرمتن',
      style: 'فارسی ساده؛ برای کسی که با خط نسخ آشنا نیست',
      family: 'QuranVazirmatn',
      url: Uri.parse(
        '${_rastikerdar}vazirmatn@v33.003/fonts/ttf/Vazirmatn-Regular.ttf',
      ),
      simplified: true,
    ),
    QuranFont(
      key: 'sahel',
      name: 'ساحل',
      style: 'فارسی ساده و گرد',
      family: 'QuranSahel',
      url: Uri.parse('${_rastikerdar}sahel-font@v3.4.0/dist/Sahel.ttf'),
      simplified: true,
    ),
  ];

  static QuranFont get standard => all.first;

  static QuranFont byKey(String? key) =>
      all.firstWhere((f) => f.key == key, orElse: () => standard);
}
