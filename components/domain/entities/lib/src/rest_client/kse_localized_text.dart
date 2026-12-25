import 'package:entities/src/enums/language.dart';

class KseLocalizedText {
  const KseLocalizedText({this.en = '', this.uk = ''});

  factory KseLocalizedText.fromJson(Object? json) {
    if (json is Map<String, Object?>) {
      final Object? enVal = json[kEnglishIsoLanguageCode];
      final Object? ukVal = json[kUkrainianIsoLanguageCode];
      return KseLocalizedText(
        en: enVal is String ? enVal : '',
        uk: ukVal is String ? ukVal : '',
      );
    }
    return const KseLocalizedText();
  }

  final String en;
  final String uk;

  String getTextForLanguage(Language language) {
    if (language.isUkrainian && uk.isNotEmpty) {
      return uk;
    } else if (en.isNotEmpty) {
      return en;
    } else {
      return uk;
    }
  }

  bool get isNotEmpty => en.isNotEmpty || uk.isNotEmpty;

  Map<String, Object?> toJson() => <String, Object?>{
    kEnglishIsoLanguageCode: en,
    kUkrainianIsoLanguageCode: uk,
  };
}
