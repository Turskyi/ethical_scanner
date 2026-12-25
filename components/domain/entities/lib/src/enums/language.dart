/// [Language] is an `enum` object that contains all supported languages by
/// project.
enum Language {
  en(
    name: _englishLanguage,
    isoLanguageCode: kEnglishIsoLanguageCode,
    flag: '🇬🇧',
  ),
  uk(
    name: _ukrainianLanguage,
    isoLanguageCode: kUkrainianIsoLanguageCode,
    flag: '🇺🇦',
  );

  const Language({
    required this.name,
    required this.isoLanguageCode,
    required this.flag,
  });

  final String name;
  final String isoLanguageCode;
  final String flag;

  bool get isEnglish => this == Language.en;
  bool get isUkrainian => this == Language.uk;

  static Language fromIsoLanguageCode(String isoLanguageCode) {
    switch (isoLanguageCode.trim().toLowerCase()) {
      case kEnglishIsoLanguageCode:
        return Language.en;
      case kUkrainianIsoLanguageCode:
        return Language.uk;
      default:
        return Language.en;
    }
  }
}

const String kEnglishIsoLanguageCode = 'en';
const String kUkrainianIsoLanguageCode = 'uk';
const String _englishLanguage = 'English';
const String _ukrainianLanguage = 'Ukrainian';
