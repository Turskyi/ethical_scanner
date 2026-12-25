import 'package:entities/entities.dart';
import 'package:ethical_scanner/data/data_sources/local/local_data_source_impl.dart';
import 'package:ethical_scanner/data/data_sources/local/reported_origins.g.dart';
import 'package:ethical_scanner/res/enums/settings.dart';
import 'package:mockito/mockito.dart';

import 'mock_shared_preferences.dart';

class MockLocalDataSourceImpl extends Mock implements LocalDataSourceImpl {
  factory MockLocalDataSourceImpl() => _instance;

  MockLocalDataSourceImpl._internal();

  static final MockLocalDataSourceImpl _instance =
      MockLocalDataSourceImpl._internal();
  late final MockSharedPreferences _sharedPrefs = MockSharedPreferences();

  @override
  Future<void> init() {
    return Future<void>.value();
  }

  @override
  Set<IsoCountry> getGs1IsoCountriesFromBarcode(String barcode) {
    return LocalDataSourceImpl().getGs1IsoCountriesFromBarcode(barcode);
  }

  @override
  String getReportedOriginFromBarcode(String barcode) {
    if (barcode.length < 3) {
      return '';
    } else {
      return kReportedOriginMap[barcode.substring(0, 3)] ?? '';
    }
  }

  @override
  List<String> getReportedOriginPhotoFileNamesFromBarcode(String barcode) {
    if (barcode.length < 3) {
      return const <String>[];
    } else {
      return kReportedOriginPhotoFileNamesMap[barcode.substring(0, 3)] ??
          const <String>[];
    }
  }

  @override
  bool isEnglishBook(String barcode) {
    final List<int> digits = barcode.codeUnits
        .where((int char) => char >= 48 && char <= 57)
        .map((int char) => char - 48)
        .toList();

    if (digits.length != 13) {
      return false;
    }

    // Check if it starts with "978" (common Book-land prefix)
    if (digits.sublist(0, 3).join() != '978') {
      return false;
    }
    return true;
  }

  @override
  Future<bool> savePrecipitationState(bool isPrecipitationFalling) =>
      _sharedPrefs.setBool(
        Settings.precipitationFalling.key,
        isPrecipitationFalling,
      );

  @override
  bool getPrecipitationState() =>
      _sharedPrefs.getBool(Settings.precipitationFalling.key) ?? true;

  @override
  Future<bool> saveSoundPreference(bool isSoundOn) =>
      _sharedPrefs.setBool(Settings.sound.key, isSoundOn);

  @override
  bool getSoundPreference() =>
      _sharedPrefs.getBool(Settings.sound.key) ?? false;

  @override
  String getLanguageIsoCode() => 'mock';

  @override
  Future<bool> saveLanguageIsoCode(String languageIsoCode) =>
      _sharedPrefs.setString(Settings.languageIsoCode.key, languageIsoCode);

  @override
  Future<List<TerrorismSponsor>> getTerrorismSponsors() async {
    return const <TerrorismSponsor>[];
  }
}
