import 'dart:async';
import 'dart:convert';

import 'package:entities/entities.dart';
import 'package:ethical_scanner/data/data_sources/local/reported_origins.g.dart';
import 'package:ethical_scanner/data/data_sources/remote/models/russia_sponsors_response/russia_sponsor_response.dart';
import 'package:ethical_scanner/res/enums/settings.dart';
import 'package:ethical_scanner/services/home_widget_navigation_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:interface_adapters/interface_adapters.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalDataSourceImpl implements LocalDataSource {
  factory LocalDataSourceImpl() => _instance;

  LocalDataSourceImpl._internal();

  static final LocalDataSourceImpl _instance = LocalDataSourceImpl._internal();
  late final SharedPreferences _preferences;

  @override
  Future<void> init() {
    return SharedPreferences.getInstance().then(
      (SharedPreferences prefs) => _preferences = prefs,
    );
  }

  /// GS1 country associated with the barcode prefix.
  ///
  /// This indicates which GS1 Member Organization's country registered the
  /// barcode - NOT the country where the product was manufactured.
  ///
  /// References:
  /// https://internationalbarcodes.com/barcode-country-codes/
  /// https://en.wikipedia.org/wiki/List_of_GS1_country_codes
  /// https://gs1.se/en/guides/documentation/code-lists/t3784-country-code/
  @override
  Set<IsoCountry> getGs1IsoCountriesFromBarcode(String barcode) {
    if (barcode.length >= 3 &&
        countryCodeMap.containsKey(barcode.substring(0, 3))) {
      final Set<IsoCountry>? match = countryCodeMap[barcode.substring(0, 3)];
      if (match != null) {
        return match;
      } else {
        return const <IsoCountry>{};
      }
    } else if (barcode.length >= 2 &&
        countryCodeMap.containsKey(barcode.substring(0, 2))) {
      final Set<IsoCountry>? match = countryCodeMap[barcode.substring(0, 2)];
      if (match != null) {
        return match;
      } else {
        return const <IsoCountry>{};
      }
    } else if (barcode.isNotEmpty &&
        countryCodeMap.containsKey(barcode.substring(0, 1))) {
      final Set<IsoCountry>? match = countryCodeMap[barcode.substring(0, 1)];
      if (match != null) {
        return match;
      } else {
        return const <IsoCountry>{};
      }
    } else {
      return const <IsoCountry>{};
    }
  }

  /// Prefixes are kept as Strings rather than integers to preserve leading
  /// zeros (e.g., '0', '000', '012') and avoid collisions or loss of precision
  /// across 1-, 2-, and 3-digit variable-length GS1 prefix lookups.
  static const Map<String, Set<IsoCountry>>
  countryCodeMap = <String, Set<IsoCountry>>{
    '0': <IsoCountry>{IsoCountry.unitedStates, IsoCountry.canada},
    // '000' covers both the US and Canada due to the historical
    // shared North American UPC numbering system administered by GS1 US/UCC—
    // this is strictly a technical GS1 administrative prefix assignment,
    // not a trade agreement or sharing pact during trade disputes!
    '000': <IsoCountry>{IsoCountry.unitedStates, IsoCountry.canada},
    '001': <IsoCountry>{IsoCountry.unitedStates},
    '002': <IsoCountry>{IsoCountry.unitedStates},
    '003': <IsoCountry>{IsoCountry.unitedStates},
    '004': <IsoCountry>{IsoCountry.unitedStates},
    '005': <IsoCountry>{IsoCountry.unitedStates},
    '006': <IsoCountry>{IsoCountry.unitedStates},
    '007': <IsoCountry>{IsoCountry.unitedStates},
    '008': <IsoCountry>{IsoCountry.unitedStates},
    '009': <IsoCountry>{IsoCountry.unitedStates},
    '010': <IsoCountry>{IsoCountry.unitedStates},
    '011': <IsoCountry>{IsoCountry.unitedStates},
    '012': <IsoCountry>{IsoCountry.unitedStates},
    '013': <IsoCountry>{IsoCountry.unitedStates},
    '014': <IsoCountry>{IsoCountry.unitedStates},
    '015': <IsoCountry>{IsoCountry.unitedStates},
    '016': <IsoCountry>{IsoCountry.unitedStates},
    '017': <IsoCountry>{IsoCountry.unitedStates},
    '018': <IsoCountry>{IsoCountry.unitedStates},
    '019': <IsoCountry>{IsoCountry.unitedStates, IsoCountry.canada},
    '020': <IsoCountry>{IsoCountry.unitedStates},
    '024': <IsoCountry>{IsoCountry.unitedStates},
    '028': <IsoCountry>{IsoCountry.unitedStates},
    '030': <IsoCountry>{IsoCountry.unitedStates},
    '031': <IsoCountry>{IsoCountry.unitedStates},
    '032': <IsoCountry>{IsoCountry.unitedStates},
    '033': <IsoCountry>{IsoCountry.unitedStates},
    '034': <IsoCountry>{IsoCountry.unitedStates},
    '035': <IsoCountry>{IsoCountry.unitedStates},
    '036': <IsoCountry>{IsoCountry.unitedStates},
    '037': <IsoCountry>{IsoCountry.unitedStates},
    '038': <IsoCountry>{IsoCountry.unitedStates},
    '039': <IsoCountry>{IsoCountry.unitedStates},
    '040': <IsoCountry>{IsoCountry.unitedStates},
    '044': <IsoCountry>{IsoCountry.unitedStates},
    '048': <IsoCountry>{IsoCountry.unitedStates},
    '050': <IsoCountry>{IsoCountry.unitedStates},
    '051': <IsoCountry>{IsoCountry.unitedStates},
    '052': <IsoCountry>{IsoCountry.unitedStates},
    '056': <IsoCountry>{IsoCountry.unitedStates},
    '057': <IsoCountry>{IsoCountry.unitedStates},
    '060': <IsoCountry>{IsoCountry.unitedStates, IsoCountry.canada},
    '061': <IsoCountry>{IsoCountry.unitedStates},
    '062': <IsoCountry>{IsoCountry.unitedStates},
    '063': <IsoCountry>{IsoCountry.unitedStates},
    '064': <IsoCountry>{IsoCountry.unitedStates},
    '065': <IsoCountry>{IsoCountry.unitedStates},
    '066': <IsoCountry>{IsoCountry.unitedStates},
    '067': <IsoCountry>{IsoCountry.unitedStates},
    '068': <IsoCountry>{IsoCountry.unitedStates},
    '069': <IsoCountry>{IsoCountry.unitedStates},
    '070': <IsoCountry>{IsoCountry.unitedStates},
    '071': <IsoCountry>{IsoCountry.unitedStates},
    '072': <IsoCountry>{IsoCountry.unitedStates},
    '073': <IsoCountry>{IsoCountry.unitedStates},
    '074': <IsoCountry>{IsoCountry.unitedStates},
    '075': <IsoCountry>{IsoCountry.unitedStates},
    '076': <IsoCountry>{IsoCountry.unitedStates},
    '077': <IsoCountry>{IsoCountry.unitedStates},
    '078': <IsoCountry>{IsoCountry.unitedStates},
    '079': <IsoCountry>{IsoCountry.unitedStates},
    '080': <IsoCountry>{IsoCountry.unitedStates},
    '081': <IsoCountry>{IsoCountry.unitedStates},
    '082': <IsoCountry>{IsoCountry.unitedStates},
    '083': <IsoCountry>{IsoCountry.unitedStates},
    '084': <IsoCountry>{IsoCountry.unitedStates},
    '085': <IsoCountry>{IsoCountry.unitedStates},
    '086': <IsoCountry>{IsoCountry.unitedStates},
    '087': <IsoCountry>{IsoCountry.unitedStates},
    '088': <IsoCountry>{IsoCountry.unitedStates},
    '089': <IsoCountry>{IsoCountry.unitedStates},
    '090': <IsoCountry>{IsoCountry.unitedStates},
    '091': <IsoCountry>{IsoCountry.unitedStates},
    '092': <IsoCountry>{IsoCountry.unitedStates},
    '093': <IsoCountry>{IsoCountry.unitedStates},
    '094': <IsoCountry>{IsoCountry.unitedStates},
    '095': <IsoCountry>{IsoCountry.unitedStates},
    '096': <IsoCountry>{IsoCountry.unitedStates},
    '097': <IsoCountry>{IsoCountry.unitedStates},
    '098': <IsoCountry>{IsoCountry.unitedStates},
    '099': <IsoCountry>{IsoCountry.unitedStates, IsoCountry.canada},
    '1': <IsoCountry>{IsoCountry.unitedStates},
    '100': <IsoCountry>{IsoCountry.unitedStates},
    '101': <IsoCountry>{IsoCountry.unitedStates},
    '102': <IsoCountry>{IsoCountry.unitedStates},
    '103': <IsoCountry>{IsoCountry.unitedStates},
    '104': <IsoCountry>{IsoCountry.unitedStates},
    '105': <IsoCountry>{IsoCountry.unitedStates},
    '106': <IsoCountry>{IsoCountry.unitedStates},
    '107': <IsoCountry>{IsoCountry.unitedStates},
    '108': <IsoCountry>{IsoCountry.unitedStates},
    '109': <IsoCountry>{IsoCountry.unitedStates},
    '110': <IsoCountry>{IsoCountry.unitedStates},
    '111': <IsoCountry>{IsoCountry.unitedStates},
    '112': <IsoCountry>{IsoCountry.unitedStates},
    '113': <IsoCountry>{IsoCountry.unitedStates},
    '114': <IsoCountry>{IsoCountry.unitedStates},
    '115': <IsoCountry>{IsoCountry.unitedStates},
    '116': <IsoCountry>{IsoCountry.unitedStates},
    '117': <IsoCountry>{IsoCountry.unitedStates},
    '118': <IsoCountry>{IsoCountry.unitedStates},
    '119': <IsoCountry>{IsoCountry.unitedStates},
    '120': <IsoCountry>{IsoCountry.unitedStates},
    '121': <IsoCountry>{IsoCountry.unitedStates},
    '122': <IsoCountry>{IsoCountry.unitedStates},
    '123': <IsoCountry>{IsoCountry.unitedStates},
    '124': <IsoCountry>{IsoCountry.canada},
    '125': <IsoCountry>{IsoCountry.unitedStates},
    '126': <IsoCountry>{IsoCountry.unitedStates},
    '127': <IsoCountry>{IsoCountry.unitedStates},
    '128': <IsoCountry>{IsoCountry.unitedStates},
    '129': <IsoCountry>{IsoCountry.unitedStates},
    '130': <IsoCountry>{IsoCountry.unitedStates},
    '131': <IsoCountry>{IsoCountry.unitedStates},
    '132': <IsoCountry>{IsoCountry.unitedStates},
    '133': <IsoCountry>{IsoCountry.unitedStates},
    '134': <IsoCountry>{IsoCountry.unitedStates},
    '135': <IsoCountry>{IsoCountry.unitedStates},
    '136': <IsoCountry>{IsoCountry.unitedStates},
    '137': <IsoCountry>{IsoCountry.unitedStates},
    '138': <IsoCountry>{IsoCountry.unitedStates},
    '139': <IsoCountry>{IsoCountry.unitedStates},
    '2': <IsoCountry>{IsoCountry.unitedStates},
    '30': <IsoCountry>{IsoCountry.france, IsoCountry.monaco},
    '31': <IsoCountry>{IsoCountry.france, IsoCountry.monaco},
    '32': <IsoCountry>{IsoCountry.france, IsoCountry.monaco},
    '33': <IsoCountry>{IsoCountry.france, IsoCountry.monaco},
    '34': <IsoCountry>{IsoCountry.france, IsoCountry.monaco},
    '35': <IsoCountry>{IsoCountry.france, IsoCountry.monaco},
    '36': <IsoCountry>{IsoCountry.france, IsoCountry.monaco},
    '37': <IsoCountry>{IsoCountry.france, IsoCountry.monaco},
    '380': <IsoCountry>{IsoCountry.bulgaria},
    '383': <IsoCountry>{IsoCountry.slovenia},
    '384': <IsoCountry>{IsoCountry.ivoryCoast},
    '385': <IsoCountry>{IsoCountry.croatia},
    '387': <IsoCountry>{IsoCountry.bosniaAndHerzegovina},
    '388': <IsoCountry>{IsoCountry.jamaica},
    '389': <IsoCountry>{IsoCountry.montenegro},
    '390': <IsoCountry>{IsoCountry.kosovo},
    '392': <IsoCountry>{IsoCountry.japan},
    '398': <IsoCountry>{IsoCountry.kazakhstan},
    '40': <IsoCountry>{IsoCountry.germany},
    '41': <IsoCountry>{IsoCountry.germany},
    '42': <IsoCountry>{IsoCountry.germany},
    '43': <IsoCountry>{IsoCountry.germany},
    '44': <IsoCountry>{IsoCountry.germany},
    '442': <IsoCountry>{IsoCountry.luxembourg},
    '446': <IsoCountry>{IsoCountry.macau},
    '45': <IsoCountry>{IsoCountry.japan},
    '46': <IsoCountry>{IsoCountry.russia},
    '470': <IsoCountry>{IsoCountry.kyrgyzstan},
    '471': <IsoCountry>{IsoCountry.taiwan},
    '474': <IsoCountry>{IsoCountry.estonia},
    '475': <IsoCountry>{IsoCountry.latvia},
    '476': <IsoCountry>{IsoCountry.azerbaijan},
    '477': <IsoCountry>{IsoCountry.lithuania},
    '478': <IsoCountry>{IsoCountry.uzbekistan},
    '479': <IsoCountry>{IsoCountry.sriLanka},
    '480': <IsoCountry>{IsoCountry.philippines},
    '481': <IsoCountry>{IsoCountry.belarus},
    // 482 is a EAN-13 barcode prefix for Ukraine
    '482': <IsoCountry>{IsoCountry.ukraine},
    '483': <IsoCountry>{IsoCountry.turkmenistan},
    '484': <IsoCountry>{IsoCountry.moldova},
    '485': <IsoCountry>{IsoCountry.armenia},
    '486': <IsoCountry>{IsoCountry.georgia},
    '487': <IsoCountry>{IsoCountry.kazakhstan},
    '488': <IsoCountry>{IsoCountry.tajikistan},
    '489': <IsoCountry>{IsoCountry.hongKong},
    '49': <IsoCountry>{IsoCountry.japan},
    '50': <IsoCountry>{IsoCountry.unitedKingdom},
    '512': <IsoCountry>{IsoCountry.oman},
    '516': <IsoCountry>{IsoCountry.namibia},
    '520': <IsoCountry>{IsoCountry.greece},
    '521': <IsoCountry>{IsoCountry.greece},
    '524': <IsoCountry>{IsoCountry.nepal},
    '528': <IsoCountry>{IsoCountry.lebanon},
    '529': <IsoCountry>{IsoCountry.cyprus},
    '530': <IsoCountry>{IsoCountry.albania},
    '531': <IsoCountry>{IsoCountry.northMacedonia},
    '533': <IsoCountry>{IsoCountry.aruba},
    '534': <IsoCountry>{IsoCountry.sintMaarten},
    '535': <IsoCountry>{IsoCountry.malta},
    '539': <IsoCountry>{IsoCountry.ireland},
    '54': <IsoCountry>{IsoCountry.belgium, IsoCountry.luxembourg},
    '554': <IsoCountry>{IsoCountry.newZealand},
    '558': <IsoCountry>{IsoCountry.nicaragua},
    '560': <IsoCountry>{IsoCountry.portugal},
    '562': <IsoCountry>{IsoCountry.niger},
    '566': <IsoCountry>{IsoCountry.nigeria},
    '569': <IsoCountry>{IsoCountry.iceland},
    '57': <IsoCountry>{
      IsoCountry.denmark,
      IsoCountry.faroeIslands,
      IsoCountry.greenland,
    },
    '590': <IsoCountry>{IsoCountry.poland},
    '591': <IsoCountry>{IsoCountry.panama},
    '594': <IsoCountry>{IsoCountry.romania},
    '598': <IsoCountry>{IsoCountry.papuaNewGuinea},
    '599': <IsoCountry>{IsoCountry.hungary},
    '600': <IsoCountry>{IsoCountry.southAfrica},
    '601': <IsoCountry>{IsoCountry.southAfrica},
    '603': <IsoCountry>{IsoCountry.ghana},
    '604': <IsoCountry>{IsoCountry.senegal},
    '607': <IsoCountry>{IsoCountry.oman},
    '608': <IsoCountry>{IsoCountry.bahrain},
    '609': <IsoCountry>{IsoCountry.mauritius},
    '611': <IsoCountry>{IsoCountry.morocco},
    '613': <IsoCountry>{IsoCountry.algeria},
    '615': <IsoCountry>{IsoCountry.nigeria},
    '616': <IsoCountry>{IsoCountry.kenya},
    '617': <IsoCountry>{IsoCountry.cameroon},
    '618': <IsoCountry>{IsoCountry.ivoryCoast},
    '619': <IsoCountry>{IsoCountry.tunisia},
    '620': <IsoCountry>{IsoCountry.tanzania},
    '621': <IsoCountry>{IsoCountry.syria},
    '622': <IsoCountry>{IsoCountry.egypt},
    '624': <IsoCountry>{IsoCountry.libya},
    '625': <IsoCountry>{IsoCountry.jordan},
    '626': <IsoCountry>{IsoCountry.iran},
    '627': <IsoCountry>{IsoCountry.kuwait},
    '628': <IsoCountry>{IsoCountry.saudiArabia},
    '629': <IsoCountry>{IsoCountry.unitedArabEmirates},
    '630': <IsoCountry>{IsoCountry.qatar},
    '631': <IsoCountry>{IsoCountry.namibia},
    '632': <IsoCountry>{IsoCountry.peru},
    '64': <IsoCountry>{IsoCountry.finland},
    '680': <IsoCountry>{IsoCountry.china},
    '681': <IsoCountry>{IsoCountry.china},
    '682': <IsoCountry>{IsoCountry.saoTomeAndPrincipe},
    '686': <IsoCountry>{IsoCountry.saudiArabia},
    '688': <IsoCountry>{IsoCountry.senegal},
    '69': <IsoCountry>{IsoCountry.china},
    '70': <IsoCountry>{IsoCountry.norway},
    '710': <IsoCountry>{IsoCountry.southAfrica},
    '716': <IsoCountry>{IsoCountry.zimbabwe},
    '728': <IsoCountry>{IsoCountry.southSudan},
    '729': <IsoCountry>{IsoCountry.israel},
    '73': <IsoCountry>{IsoCountry.sweden},
    '740': <IsoCountry>{IsoCountry.guatemala},
    '741': <IsoCountry>{IsoCountry.elSalvador},
    '742': <IsoCountry>{IsoCountry.honduras},
    '743': <IsoCountry>{IsoCountry.nicaragua},
    '744': <IsoCountry>{IsoCountry.costaRica},
    '745': <IsoCountry>{IsoCountry.panama},
    '746': <IsoCountry>{IsoCountry.dominicanRepublic},
    '748': <IsoCountry>{IsoCountry.eswatini},
    '750': <IsoCountry>{IsoCountry.mexico},
    '754': <IsoCountry>{IsoCountry.canada},
    '755': <IsoCountry>{IsoCountry.canada},
    '759': <IsoCountry>{IsoCountry.venezuela, IsoCountry.mexico},
    '76': <IsoCountry>{IsoCountry.switzerland, IsoCountry.liechtenstein},
    '770': <IsoCountry>{IsoCountry.colombia},
    '771': <IsoCountry>{IsoCountry.colombia},
    '773': <IsoCountry>{IsoCountry.uruguay},
    '775': <IsoCountry>{IsoCountry.peru},
    '777': <IsoCountry>{IsoCountry.bolivia},
    '778': <IsoCountry>{IsoCountry.argentina},
    '779': <IsoCountry>{IsoCountry.argentina},
    '780': <IsoCountry>{IsoCountry.chile},
    '784': <IsoCountry>{IsoCountry.paraguay},
    '786': <IsoCountry>{IsoCountry.ecuador},
    '788': <IsoCountry>{IsoCountry.tunisia},
    '789': <IsoCountry>{IsoCountry.brazil},
    '790': <IsoCountry>{IsoCountry.brazil},
    '792': <IsoCountry>{IsoCountry.turkey},
    '795': <IsoCountry>{IsoCountry.turkmenistan},
    '80': <IsoCountry>{
      IsoCountry.italy,
      IsoCountry.sanMarino,
      IsoCountry.vaticanCity,
    },
    '81': <IsoCountry>{
      IsoCountry.italy,
      IsoCountry.sanMarino,
      IsoCountry.vaticanCity,
    },
    '82': <IsoCountry>{
      IsoCountry.italy,
      IsoCountry.sanMarino,
      IsoCountry.vaticanCity,
    },
    '83': <IsoCountry>{
      IsoCountry.italy,
      IsoCountry.sanMarino,
      IsoCountry.vaticanCity,
    },
    '84': <IsoCountry>{IsoCountry.spain, IsoCountry.andorra},
    '850': <IsoCountry>{IsoCountry.cuba},
    '854': <IsoCountry>{IsoCountry.burkinaFaso},
    '858': <IsoCountry>{IsoCountry.slovakia},
    '859': <IsoCountry>{IsoCountry.czechia},
    '860': <IsoCountry>{IsoCountry.serbia},
    '862': <IsoCountry>{IsoCountry.venezuela},
    '865': <IsoCountry>{IsoCountry.mongolia},
    '867': <IsoCountry>{IsoCountry.northKorea},
    '868': <IsoCountry>{IsoCountry.turkey},
    '869': <IsoCountry>{IsoCountry.turkey},
    '87': <IsoCountry>{IsoCountry.netherlands},
    '880': <IsoCountry>{IsoCountry.southKorea},
    '881': <IsoCountry>{IsoCountry.southKorea},
    '882': <IsoCountry>{IsoCountry.samoa},
    '883': <IsoCountry>{IsoCountry.myanmar},
    '884': <IsoCountry>{IsoCountry.cambodia},
    '885': <IsoCountry>{IsoCountry.thailand},
    '887': <IsoCountry>{IsoCountry.yemen},
    '888': <IsoCountry>{IsoCountry.singapore},
    '890': <IsoCountry>{IsoCountry.india},
    '893': <IsoCountry>{IsoCountry.vietnam},
    '894': <IsoCountry>{IsoCountry.zambia},
    '896': <IsoCountry>{IsoCountry.pakistan},
    '899': <IsoCountry>{IsoCountry.indonesia},
    '90': <IsoCountry>{IsoCountry.austria},
    '91': <IsoCountry>{IsoCountry.austria},
    '93': <IsoCountry>{IsoCountry.australia},
    '94': <IsoCountry>{IsoCountry.newZealand},
    '955': <IsoCountry>{IsoCountry.malaysia},
    '958': <IsoCountry>{IsoCountry.macau},
  };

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
    const int asciiZero = 48;
    const int asciiNine = 57;

    final List<int> digits = barcode.codeUnits
        .where((int char) => char >= asciiZero && char <= asciiNine)
        .map((int char) => char - asciiZero)
        .toList();

    if (digits.length != 13) {
      return false;
    }

    // Check if it starts with "978" (common Book-land prefix).
    if (digits.sublist(0, 3).join() != '978') {
      return false;
    } else {
      return true;
    }
  }

  @override
  Future<bool> savePrecipitationState(bool isPrecipitationFalling) {
    return _preferences.setBool(
      Settings.precipitationFalling.key,
      isPrecipitationFalling,
    );
  }

  @override
  bool getPrecipitationState() {
    return _preferences.getBool(Settings.precipitationFalling.key) ?? true;
  }

  @override
  Future<bool> saveSoundPreference(bool isSoundOn) {
    return _preferences.setBool(Settings.sound.key, isSoundOn);
  }

  @override
  bool getSoundPreference() {
    return _preferences.getBool(Settings.sound.key) ?? false;
  }

  @override
  String getLanguageIsoCode() {
    final String? savedLanguageIsoCode = _preferences.getString(
      Settings.languageIsoCode.key,
    );

    final bool isSavedLanguageSupported =
        savedLanguageIsoCode != null &&
        Language.values.any(
          (Language lang) => lang.isoLanguageCode == savedLanguageIsoCode,
        );

    final String systemLanguageCode =
        PlatformDispatcher.instance.locale.languageCode;

    String defaultLanguageCode =
        Language.values.any(
          (Language lang) => lang.isoLanguageCode == systemLanguageCode,
        )
        ? systemLanguageCode
        : Language.en.isoLanguageCode;

    final String host = Uri.base.host;
    if (host.startsWith('${Language.uk.isoLanguageCode}.')) {
      defaultLanguageCode = Language.uk.isoLanguageCode;
    }

    return isSavedLanguageSupported
        ? savedLanguageIsoCode
        : defaultLanguageCode;
  }

  @override
  Future<bool> saveLanguageIsoCode(String languageIsoCode) {
    final bool isSupported = Language.values.any(
      (Language lang) => lang.isoLanguageCode == languageIsoCode,
    );

    final String safeLanguageCode = isSupported
        ? languageIsoCode
        : Language.en.isoLanguageCode;

    unawaited(
      HomeWidgetNavigationService.updateWidgetLanguage(safeLanguageCode),
    );

    return _preferences.setString(
      Settings.languageIsoCode.key,
      safeLanguageCode,
    );
  }

  static const String _leaveRussiaCachePrefix = 'leave_russia_cache_';

  @override
  String? getLeaveRussiaCache(String barcode) {
    return _preferences.getString('$_leaveRussiaCachePrefix$barcode');
  }

  @override
  /// Caches the Leave Russia lookup result for the specified [barcode].
  ///
  /// - [jsonString]: The JSON string to store. This is typically obtained by
  ///   calling `jsonEncode(response.toJson())` on a successful
  ///   [KseResponse] from the KSE Institute / Leave Russia API, or the sentinel string
  ///   `'NOT_FOUND'` to record a confirmed cache miss (no company found).
  /// - How to use: Call this method with the barcode and the serialized JSON
  ///   string (or `'NOT_FOUND'`) after querying the Leave Russia API to persist
  ///   the result locally in SharedPreferences and avoid redundant network
  ///   requests.
  Future<bool> saveLeaveRussiaCache({
    required String barcode,
    required String jsonString,
  }) {
    return _preferences.setString(
      '$_leaveRussiaCachePrefix$barcode',
      jsonString,
    );
  }

  List<TerrorismSponsor>? _cachedTerrorismSponsors;

  @override
  Future<List<TerrorismSponsor>> getTerrorismSponsors() async {
    if (_cachedTerrorismSponsors != null) {
      return _cachedTerrorismSponsors!;
    } else {
      try {
        final String jsonString = await rootBundle.loadString(
          'assets/data/russia_sponsors.json',
        );
        final Object? decodedJson = jsonDecode(jsonString);
        if (decodedJson is List<Object?>) {
          final List<RussiaSponsorResponse> sponsors =
              <RussiaSponsorResponse>[];
          for (final Object? item in decodedJson) {
            if (item is Map<String, Object?>) {
              sponsors.add(RussiaSponsorResponse.fromJson(item));
            }
          }
          _cachedTerrorismSponsors = sponsors;
          return sponsors;
        } else {
          return const <TerrorismSponsor>[];
        }
      } catch (e, stack) {
        debugPrint('Error loading local terrorism sponsors asset: $e\n$stack');
        return const <TerrorismSponsor>[];
      }
    }
  }
}
