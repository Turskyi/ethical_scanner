import 'package:entities/src/enums/language.dart';

class KseCompanyPage {
  const KseCompanyPage({this.en = '', this.uk = ''});

  factory KseCompanyPage.fromJson(Object? json) {
    final Map<String, Object?> map = json is Map<String, Object?>
        ? json
        : const <String, Object?>{};
    final Object? enVal = map[_enJsonKey];
    final Object? ukVal = map[_ukJsonKey];
    return KseCompanyPage(
      en: enVal is String ? enVal : '',
      uk: ukVal is String ? ukVal : '',
    );
  }

  final String en;
  final String uk;

  static const String defaultUrl = 'https://b4ukraine.org/what-we-do';
  static const String _enJsonKey = kEnglishIsoLanguageCode;
  static const String _ukJsonKey = kUkrainianIsoLanguageCode;

  String getUrlForLanguage(Language language) {
    final String raw = (language.isUkrainian && uk.isNotEmpty)
        ? uk
        : en.isNotEmpty
        ? en
        : uk;
    if (raw.isEmpty) {
      return '';
    } else {
      return convertToB4UkraineUrl(raw);
    }
  }

  static String convertToB4UkraineUrl(String raw) {
    if (raw.isEmpty) {
      return defaultUrl;
    } else if (raw.contains('b4ukraine.org')) {
      return raw;
    } else {
      final Uri? uri = Uri.tryParse(raw);
      final String path = uri != null ? uri.path : raw;
      final List<String> segments = path
          .split('/')
          .where((String s) => s.isNotEmpty)
          .toList();
      final List<String> filtered = segments.where((String s) {
        return s != kUkrainianIsoLanguageCode && s != kEnglishIsoLanguageCode;
      }).toList();
      final String? slug = filtered.lastOrNull;
      if (slug != null && slug.isNotEmpty) {
        return '$defaultUrl/$slug';
      } else {
        return defaultUrl;
      }
    }
  }

  Map<String, Object?> toJson() => <String, Object?>{
    _enJsonKey: en,
    _ukJsonKey: uk,
  };
}
