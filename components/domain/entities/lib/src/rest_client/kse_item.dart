import 'kse_company_page.dart';
import 'kse_localized_text.dart';
import 'kse_reason.dart';
import 'kse_stat.dart';
import 'kse_status.dart';

class KseItem {
  const KseItem({
    this.name = '',
    this.companyName = '',
    this.status,
    this.companyPage,
    this.country,
    this.detailedStatus,
    this.about,
    this.localbus,
    this.reason,
    this.stats = const <KseStat>[],
  });

  factory KseItem.fromJson(Object? json) {
    final Map<String, Object?> map = json is Map<String, Object?>
        ? json
        : const <String, Object?>{};
    final Object? nameVal = map[_nameJsonKey];
    final Object? companyNameVal = map[_companyNameJsonKey];
    final Object? statusVal = map[_statusJsonKey];
    final Object? companyPageVal = map[_companyPageJsonKey];
    final Object? countryVal = map[_countryJsonKey];
    final Object? detailedStatusVal = map[_detailedStatusJsonKey];
    final Object? aboutVal = map[_aboutJsonKey];
    final Object? localbusVal = map[_localbusJsonKey];
    final Object? reasonVal = map[_reasonJsonKey];
    final Object? statsVal = map[_statsJsonKey];

    final List<KseStat> parsedStats = statsVal is List
        ? statsVal
              .whereType<Map<String, Object?>>()
              .map((Map<String, Object?> e) => KseStat.fromJson(e))
              .toList()
        : const <KseStat>[];

    return KseItem(
      name: nameVal is String ? nameVal : '',
      companyName: companyNameVal is String ? companyNameVal : '',
      status: statusVal is Map<String, Object?>
          ? KseStatus.fromJson(statusVal)
          : null,
      companyPage: companyPageVal is Map<String, Object?>
          ? KseCompanyPage.fromJson(companyPageVal)
          : null,
      country: countryVal is Map<String, Object?>
          ? KseLocalizedText.fromJson(countryVal)
          : null,
      detailedStatus: detailedStatusVal is Map<String, Object?>
          ? KseLocalizedText.fromJson(detailedStatusVal)
          : null,
      about: aboutVal is Map<String, Object?>
          ? KseLocalizedText.fromJson(aboutVal)
          : null,
      localbus: localbusVal is Map<String, Object?>
          ? KseLocalizedText.fromJson(localbusVal)
          : null,
      reason: reasonVal is Map<String, Object?>
          ? KseReason.fromJson(reasonVal)
          : null,
      stats: parsedStats,
    );
  }

  final String name;
  final String companyName;
  final KseStatus? status;
  final KseCompanyPage? companyPage;
  final KseLocalizedText? country;
  final KseLocalizedText? detailedStatus;
  final KseLocalizedText? about;
  final KseLocalizedText? localbus;
  final KseReason? reason;
  final List<KseStat> stats;

  static const String _nameJsonKey = 'name';
  static const String _companyNameJsonKey = 'company_name';
  static const String _statusJsonKey = 'status';
  static const String _companyPageJsonKey = 'companypage';
  static const String _countryJsonKey = 'country';
  static const String _detailedStatusJsonKey = 'detailedStatus';
  static const String _aboutJsonKey = 'about';
  static const String _localbusJsonKey = 'localbus';
  static const String _reasonJsonKey = 'reason';
  static const String _statsJsonKey = 'stats';

  String get displayName => companyName.isNotEmpty ? companyName : name;

  bool get hasDetails {
    final KseLocalizedText? currentAbout = about;
    final KseLocalizedText? currentLocalbus = localbus;
    final KseReason? currentReason = reason;
    return (currentAbout != null && currentAbout.isNotEmpty) ||
        (currentLocalbus != null && currentLocalbus.isNotEmpty) ||
        (currentReason != null && currentReason.value.isNotEmpty) ||
        stats.isNotEmpty;
  }

  Map<String, Object?> toJson() {
    final KseStatus? currentStatus = status;
    final KseCompanyPage? currentPage = companyPage;
    final KseLocalizedText? currentCountry = country;
    final KseLocalizedText? currentDetailedStatus = detailedStatus;
    final KseLocalizedText? currentAbout = about;
    final KseLocalizedText? currentLocalbus = localbus;
    final KseReason? currentReason = reason;

    return <String, Object?>{
      _nameJsonKey: name,
      _companyNameJsonKey: companyName,
      if (currentStatus != null) _statusJsonKey: currentStatus.toJson(),
      if (currentPage != null) _companyPageJsonKey: currentPage.toJson(),
      if (currentCountry != null) _countryJsonKey: currentCountry.toJson(),
      if (currentDetailedStatus != null)
        _detailedStatusJsonKey: currentDetailedStatus.toJson(),
      if (currentAbout != null) _aboutJsonKey: currentAbout.toJson(),
      if (currentLocalbus != null) _localbusJsonKey: currentLocalbus.toJson(),
      if (currentReason != null) _reasonJsonKey: currentReason.toJson(),
      if (stats.isNotEmpty)
        _statsJsonKey: stats.map((KseStat s) => s.toJson()).toList(),
    };
  }
}
