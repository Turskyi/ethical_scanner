import 'kse_localized_text.dart';

class KseStat {
  const KseStat({
    this.val = const KseLocalizedText(),
    this.name = const KseLocalizedText(),
    this.key = '',
  });

  factory KseStat.fromJson(Object? json) {
    if (json is Map<String, Object?>) {
      final Object? valJson = json[_valJsonKey];
      final Object? nameJson = json[_nameJsonKey];
      final Object? keyVal = nameJson is Map<String, Object?>
          ? nameJson[_keyJsonKey]
          : null;
      return KseStat(
        val: KseLocalizedText.fromJson(valJson),
        name: KseLocalizedText.fromJson(nameJson),
        key: keyVal is String ? keyVal : '',
      );
    } else {
      return const KseStat();
    }
  }

  final KseLocalizedText val;
  final KseLocalizedText name;
  final String key;

  static const String _valJsonKey = 'statsval';
  static const String _nameJsonKey = 'statsname';
  static const String _keyJsonKey = 'key';

  Map<String, Object?> toJson() => <String, Object?>{
    _valJsonKey: val.toJson(),
    _nameJsonKey: <String, Object?>{_keyJsonKey: key, ...name.toJson()},
  };
}
