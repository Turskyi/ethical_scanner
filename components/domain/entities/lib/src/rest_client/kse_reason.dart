import 'kse_localized_text.dart';

class KseReason {
  const KseReason({this.name = '', this.value = const KseLocalizedText()});

  factory KseReason.fromJson(Object? json) {
    if (json is Map<String, Object?>) {
      final Object? nameVal = json[_nameJsonKey];
      final Object? valueJson = json[_valueJsonKey];
      return KseReason(
        name: nameVal is String ? nameVal : '',
        value: KseLocalizedText.fromJson(valueJson),
      );
    }
    return const KseReason();
  }

  final String name;
  final KseLocalizedText value;

  static const String _nameJsonKey = 'name';
  static const String _valueJsonKey = 'value';

  Map<String, Object?> toJson() => <String, Object?>{
    _nameJsonKey: name,
    _valueJsonKey: value.toJson(),
  };
}
