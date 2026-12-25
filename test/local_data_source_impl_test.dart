import 'package:entities/entities.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'mock_local_data_source_impl.dart';

void main() {
  group('LocalDataSourceImpl', () {
    late MockLocalDataSourceImpl localDataSource;
    setUp(() async {
      WidgetsFlutterBinding.ensureInitialized();
      // await MockLocalDataSourceImpl().init();
      localDataSource = MockLocalDataSourceImpl();
    });

    test(
      'getGs1IsoCountriesFromBarcode should return expected IsoCountry sets',
      () {
        final Map<String, Set<IsoCountry>> testCases =
            <String, Set<IsoCountry>>{
              '0001234567890': <IsoCountry>{
                IsoCountry.unitedStates,
                IsoCountry.canada,
              },
              '0571234567890': <IsoCountry>{IsoCountry.unitedStates},
              '4821234567890': <IsoCountry>{IsoCountry.ukraine},
              '5701234567890': <IsoCountry>{
                IsoCountry.denmark,
                IsoCountry.faroeIslands,
                IsoCountry.greenland,
              },
              '7621234567890': <IsoCountry>{
                IsoCountry.switzerland,
                IsoCountry.liechtenstein,
              },
              '8001234567890': <IsoCountry>{
                IsoCountry.italy,
                IsoCountry.sanMarino,
                IsoCountry.vaticanCity,
              },
            };

        testCases.forEach((String barcode, Set<IsoCountry> expectedCountries) {
          final Set<IsoCountry> result = localDataSource
              .getGs1IsoCountriesFromBarcode(barcode);
          expect(result, equals(expectedCountries));
        });
      },
    );

    test('getReportedOriginFromBarcode should return the reported origin', () {
      final Map<String, String> testCases = <String, String>{
        '1951234567890': 'China',
        '6411234567890': 'United Kingdom (England)',
        '7461234567890': 'China',
        '8521234567890': 'Poland',
        '8791234567890': 'Cambodia',
      };

      testCases.forEach((String barcode, String expectedOrigin) {
        final String result = localDataSource.getReportedOriginFromBarcode(
          barcode,
        );
        expect(result, equals(expectedOrigin));
      });
    });

    test('getReportedOriginFromBarcode returns empty for unknown prefixes', () {
      final String result = localDataSource.getReportedOriginFromBarcode(
        '4601234567890',
      );
      expect(result, equals(''));
    });

    test('isEnglishBook should return true for English books', () {
      // Test cases with known ISBN-13 barcodes for English books
      final List<String> testCases = <String>[
        '9781234567890',
        '9780123456789',
        '9789876543210',
      ];

      for (final String barcode in testCases) {
        final bool result = localDataSource.isEnglishBook(barcode);
        expect(result, isTrue);
      }
    });

    test('isEnglishBook should return false for non-English books', () {
      // Test cases with non-ISBN-13 barcodes or non-English books
      final List<String> testCases = <String>[
        '1234567890123', // Not ISBN-13
        '978123456789', // Not 13 digits
        '9791234567890', // Not English book
      ];

      for (final String barcode in testCases) {
        final bool result = localDataSource.isEnglishBook(barcode);
        expect(result, isFalse);
      }
    });

    test(
      'savePrecipitationState should save and retrieve precipitation state',
      () async {
        // Arrange
        const bool isPrecipitationFalling = true;

        // Act
        await localDataSource.savePrecipitationState(isPrecipitationFalling);
        final bool result = localDataSource.getPrecipitationState();

        // Assert
        expect(result, equals(isPrecipitationFalling));
      },
    );

    test(
      'saveSoundPreference should save and retrieve sound preference',
      () async {
        // Arrange
        const bool isSoundOn = true;

        // Act
        await localDataSource.saveSoundPreference(isSoundOn);
        final bool result = localDataSource.getSoundPreference();

        // Assert
        expect(result, equals(isSoundOn));
      },
    );

    test(
      'saveLanguageIsoCode should save and retrieve language ISO code',
      () async {
        // Arrange
        const String languageIsoCode = 'mock';

        // Act
        await localDataSource.saveLanguageIsoCode(languageIsoCode);
        final String result = localDataSource.getLanguageIsoCode();

        // Assert
        expect(result, equals(languageIsoCode));
      },
    );

    test(
      'getLanguageIsoCode should return platform language if not saved',
      () async {
        // Arrange
        const String platformLanguage = 'mock';

        // Act
        final String result = localDataSource.getLanguageIsoCode();

        // Assert
        expect(result, equals(platformLanguage));
      },
    );
  });
}
