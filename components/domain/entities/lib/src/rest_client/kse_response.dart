import 'kse_item.dart';

class KseResponse {
  const KseResponse({this.data = const <KseItem>[]});

  factory KseResponse.fromJson(Object? json) {
    if (json is Map<String, Object?>) {
      final Object? dataList = json[_dataJsonKey];
      if (dataList is List) {
        final List<KseItem> items = dataList
            .whereType<Map<String, Object?>>()
            .map((Map<String, Object?> e) => KseItem.fromJson(e))
            .toList();
        return KseResponse(data: items);
      }
    }
    return const KseResponse();
  }

  final List<KseItem> data;

  /// Sentinel string cached in local storage to record a confirmed cache miss.
  static const String cacheMissSentinel = 'NOT_FOUND';
  static const String _dataJsonKey = 'data';

  KseItem? get firstItem => data.firstOrNull;

  Map<String, Object?> toJson() => <String, Object?>{
    _dataJsonKey: data.map((KseItem item) => item.toJson()).toList(),
  };
}
