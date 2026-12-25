import 'kse_company_page.dart';
import 'kse_status.dart';

class KseItem {
  const KseItem({
    this.name = '',
    this.companyName = '',
    this.status,
    this.companyPage,
  });

  factory KseItem.fromJson(Object? json) {
    final Map<String, Object?> map = json is Map<String, Object?>
        ? json
        : const <String, Object?>{};
    final Object? nameVal = map[_nameJsonKey];
    final Object? companyNameVal = map[_companyNameJsonKey];
    final Object? statusVal = map[_statusJsonKey];
    final Object? companyPageVal = map[_companyPageJsonKey];
    return KseItem(
      name: nameVal is String ? nameVal : '',
      companyName: companyNameVal is String ? companyNameVal : '',
      status: statusVal is Map<String, Object?>
          ? KseStatus.fromJson(statusVal)
          : null,
      companyPage: companyPageVal is Map<String, Object?>
          ? KseCompanyPage.fromJson(companyPageVal)
          : null,
    );
  }

  final String name;
  final String companyName;
  final KseStatus? status;
  final KseCompanyPage? companyPage;

  static const String _nameJsonKey = 'name';
  static const String _companyNameJsonKey = 'company_name';
  static const String _statusJsonKey = 'status';
  static const String _companyPageJsonKey = 'companypage';

  String get displayName => companyName.isNotEmpty ? companyName : name;

  Map<String, Object?> toJson() {
    final KseStatus? currentStatus = status;
    final KseCompanyPage? currentPage = companyPage;

    return <String, Object?>{
      _nameJsonKey: name,
      _companyNameJsonKey: companyName,
      if (currentStatus != null) _statusJsonKey: currentStatus.toJson(),
      if (currentPage != null) _companyPageJsonKey: currentPage.toJson(),
    };
  }
}
