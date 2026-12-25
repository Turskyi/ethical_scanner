import 'package:entities/src/enums/language.dart';

class KseStatus {
  const KseStatus({this.key = '', this.en = '', this.uk = ''});

  factory KseStatus.fromJson(Object? json) {
    final Map<String, Object?> map = json is Map<String, Object?>
        ? json
        : const <String, Object?>{};
    final Object? keyVal = map[_keyJsonKey];
    final Object? enVal = map[_enJsonKey];
    final Object? ukVal = map[_ukJsonKey];
    return KseStatus(
      key: keyVal is String ? keyVal : '',
      en: enVal is String ? enVal : '',
      uk: ukVal is String ? ukVal : '',
    );
  }

  final String key;
  final String en;
  final String uk;

  static const String stayKey = 'stay';
  static const String leaveKey = 'leave';
  static const String exitedKey = 'exited';

  static const String _keyJsonKey = 'key';
  static const String _enJsonKey = kEnglishIsoLanguageCode;
  static const String _ukJsonKey = kUkrainianIsoLanguageCode;

  bool get isStay => key.toLowerCase().trim() == stayKey;
  bool get isLeave => key.toLowerCase().trim() == leaveKey;
  bool get isExited => key.toLowerCase().trim() == exitedKey;
  bool get isLeavingOrExited => isLeave || isExited;

  Map<String, Object?> toJson() => <String, Object?>{
    _keyJsonKey: key,
    _enJsonKey: en,
    _ukJsonKey: uk,
  };
}
