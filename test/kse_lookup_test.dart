import 'package:entities/entities.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:use_cases/use_cases.dart';

import 'fake_product_info_gateway.dart';

void main() {
  group('KseResponse parsing', () {
    test('parses hit response correctly', () {
      final Map<String, Object?> json = <String, Object?>{
        'data': <Map<String, Object?>>[
          <String, Object?>{
            'name': 'Ferrero SpA',
            'company_name': 'Ferrero',
            'status': <String, Object?>{
              'key': 'stay',
              'en': 'Stay',
              'uk': 'Залишається',
            },
            'companypage': <String, Object?>{
              'en': 'https://leave-russia.org/ferrero',
              'uk': 'https://leave-russia.org/uk/ferrero',
            },
          },
        ],
      };

      final KseResponse response = KseResponse.fromJson(json);
      expect(response.data.length, equals(1));

      final KseItem? item = response.data.firstOrNull;
      expect(item?.displayName, equals('Ferrero'));
      expect(item?.status?.key, equals('stay'));
      expect(
        item?.companyPage?.getUrlForLanguage(Language.en),
        equals('https://b4ukraine.org/what-we-do/ferrero'),
      );
      expect(
        item?.companyPage?.getUrlForLanguage(Language.uk),
        equals('https://b4ukraine.org/what-we-do/ferrero'),
      );
    });

    test('parses empty / miss response correctly', () {
      final Map<String, Object?> json = <String, Object?>{'data': <dynamic>[]};
      final KseResponse response = KseResponse.fromJson(json);
      expect(response.data, isEmpty);
      expect(response.firstItem, isNull);
    });

    test('parses raw string or invalid json as miss', () {
      final KseResponse response = KseResponse.fromJson('Nothing was found');
      expect(response.data, isEmpty);
      expect(response.firstItem, isNull);
    });

    test(
      'parses rich company details (stats, reason, localbus, about, country)',
      () {
        final Map<String, Object?> json = <String, Object?>{
          'data': <Map<String, Object?>>[
            <String, Object?>{
              'name': 'Mondelez',
              'company_name': 'Mondelez',
              'country': <String, Object?>{
                'key': 'us',
                'en': 'USA',
                'uk': 'США',
              },
              'detailedStatus': <String, Object?>{
                'key': 'continue',
                'en': 'Continue Operations',
                'uk': 'Працює далі',
              },
              'about': <String, Object?>{
                'en': 'American multinational...',
                'uk': 'Американська компанія...',
              },
              'localbus': <String, Object?>{
                'en': '3 factories in RF...',
                'uk': '3 заводи в РФ...',
              },
              'reason': <String, Object?>{
                'name': 'Decision',
                'value': <String, Object?>{
                  'en': 'Promised...',
                  'uk': 'Пообіцяли...',
                },
              },
              'stats': <Map<String, Object?>>[
                <String, Object?>{
                  'statsval': <String, Object?>{'en': '2760', 'uk': '2760'},
                  'statsname': <String, Object?>{
                    'key': 'staff',
                    'en': 'Staff',
                    'uk': 'Персонал',
                  },
                },
              ],
            },
          ],
        };

        final KseResponse response = KseResponse.fromJson(json);
        final KseItem? item = response.data.firstOrNull;

        expect(item, isNotNull);
        expect(item?.hasDetails, isTrue);
        expect(item?.country?.getTextForLanguage(Language.uk), equals('США'));
        expect(
          item?.about?.getTextForLanguage(Language.uk),
          equals('Американська компанія...'),
        );
        expect(
          item?.localbus?.getTextForLanguage(Language.uk),
          equals('3 заводи в РФ...'),
        );
        expect(
          item?.reason?.value.getTextForLanguage(Language.uk),
          equals('Пообіцяли...'),
        );
        expect(item?.stats.length, equals(1));
        expect(
          item?.stats.first.val.getTextForLanguage(Language.uk),
          equals('2760'),
        );
      },
    );

    test(
      'convertToB4UkraineUrl converts various raw paths and URLs correctly',
      () {
        expect(
          KseCompanyPage.convertToB4UkraineUrl(
            'https://leave-russia.org/mondelez',
          ),
          equals('https://b4ukraine.org/what-we-do/mondelez'),
        );
        expect(
          KseCompanyPage.convertToB4UkraineUrl(
            'https://leave-russia.org/uk/mondelez',
          ),
          equals('https://b4ukraine.org/what-we-do/mondelez'),
        );
        expect(
          KseCompanyPage.convertToB4UkraineUrl('/mondelez'),
          equals('https://b4ukraine.org/what-we-do/mondelez'),
        );
        expect(
          KseCompanyPage.convertToB4UkraineUrl('https://leave-russia.org'),
          equals('https://b4ukraine.org/what-we-do'),
        );
        expect(
          KseCompanyPage.convertToB4UkraineUrl(''),
          equals('https://b4ukraine.org/what-we-do'),
        );
      },
    );
  });

  group('GetProductInfoUseCase with KSE Institute lookup', () {
    test(
      '062020023131 drops leading 0 and maps stay status to active sponsor red',
      () async {
        String? queriedBarcode;
        final FakeProductInfoGateway fakeGateway = FakeProductInfoGateway(
          offProduct: const ProductInfo(
            barcode: '062020023131',
            responseType: ProductResponseType.barcodeOnly,
          ),
          leaveRussiaResponse: const KseResponse(
            data: <KseItem>[
              KseItem(
                name: 'Ferrero SpA',
                companyName: 'Ferrero',
                status: KseStatus(key: 'stay'),
                companyPage: KseCompanyPage(
                  en: 'https://leave-russia.org/ferrero',
                ),
              ),
            ],
          ),
          onGetLeaveRussiaInfo: (String barcode, Language language) {
            queriedBarcode = barcode;
          },
        );

        final GetProductInfoUseCase useCase = GetProductInfoUseCase(
          fakeGateway,
        );
        final ProductInfo result = await useCase.call(
          const LocalizedCode(code: '062020023131', language: Language.en),
        );

        expect(queriedBarcode, equals('62020023131'));
        expect(result.brand, equals('Ferrero'));
        expect(result.isCompanyTerrorismSponsor, isTrue);
        expect(
          result.leaveRussiaUrl,
          equals('https://b4ukraine.org/what-we-do/ferrero'),
        );
      },
    );

    test('barcode starting with 46 does NOT call KSE lookup', () async {
      int callCount = 0;
      final FakeProductInfoGateway fakeGateway = FakeProductInfoGateway(
        offProduct: const ProductInfo(barcode: '4601234567890'),
        onGetLeaveRussiaInfo: (String barcode, Language language) {
          callCount++;
        },
      );

      final GetProductInfoUseCase useCase = GetProductInfoUseCase(fakeGateway);
      final ProductInfo result = await useCase.call(
        const LocalizedCode(code: '4601234567890', language: Language.en),
      );

      expect(callCount, equals(0));
      expect(result.isFromRussia, isTrue);
    });

    test('barcode starting with 481 does NOT call KSE lookup', () async {
      int callCount = 0;
      final FakeProductInfoGateway fakeGateway = FakeProductInfoGateway(
        offProduct: const ProductInfo(barcode: '4810123456789'),
        onGetLeaveRussiaInfo: (String barcode, Language language) {
          callCount++;
        },
      );

      final GetProductInfoUseCase useCase = GetProductInfoUseCase(fakeGateway);
      final ProductInfo result = await useCase.call(
        const LocalizedCode(code: '4810123456789', language: Language.en),
      );

      expect(callCount, equals(0));
      expect(result.isFromBelarus, isTrue);
    });

    test('exited or leave status is not marked red and allows OFF vegetarian '
        'to turn green', () async {
      final FakeProductInfoGateway fakeGateway = FakeProductInfoGateway(
        offProduct: const ProductInfo(
          barcode: '3017620422003',
          brand: 'Danone',
          vegetarian: Vegetarian.positive,
        ),
        leaveRussiaResponse: const KseResponse(
          data: <KseItem>[
            KseItem(
              name: 'Danone',
              companyName: 'Danone',
              status: KseStatus(key: 'exited'),
              companyPage: KseCompanyPage(
                en: 'https://leave-russia.org/danone',
              ),
            ),
          ],
        ),
      );

      final GetProductInfoUseCase useCase = GetProductInfoUseCase(fakeGateway);
      final ProductInfo result = await useCase.call(
        const LocalizedCode(code: '3017620422003', language: Language.en),
      );

      expect(result.isCompanyTerrorismSponsor, isFalse);
      expect(
        result.leaveRussiaUrl,
        equals('https://b4ukraine.org/what-we-do/danone'),
      );
      expect(result.isVegetarian, isTrue);
    });

    test(
      'failed request falls back to standard OFF and Yale list behavior',
      () async {
        final FakeProductInfoGateway fakeGateway = FakeProductInfoGateway(
          offProduct: const ProductInfo(
            barcode: '123456789',
            brand: 'SomeBrand',
          ),
          shouldThrowLeaveRussiaError: true,
        );

        final GetProductInfoUseCase useCase = GetProductInfoUseCase(
          fakeGateway,
        );
        final ProductInfo result = await useCase.call(
          const LocalizedCode(code: '123456789', language: Language.en),
        );

        expect(result.brand, equals('SomeBrand'));
        expect(result.isCompanyTerrorismSponsor, isFalse);
      },
    );

    test('fallback to russia_sponsors.json populates kseItem when barcode API '
        'misses', () async {
      final FakeProductInfoGateway fakeGateway = FakeProductInfoGateway(
        offProduct: const ProductInfo(
          barcode: '066721028365',
          brand: 'Christie',
          name: 'Holiday Crackers',
        ),
        tourismSponsors: const <TerrorismSponsor>[
          _TestSponsor(
            id: '1',
            name: 'Mondelez - Nabisco',
            brands: 'Christie, Mondelez',
            status: 'Buying Time',
            country: 'United States',
            description: 'Mondelez International description...',
            action: 'Scaling back...',
            websiteUrl: 'https://b4ukraine.org/what-we-do/mondelez',
          ),
        ],
      );

      final GetProductInfoUseCase useCase = GetProductInfoUseCase(fakeGateway);
      final ProductInfo result = await useCase.call(
        const LocalizedCode(code: '066721028365', language: Language.uk),
      );

      expect(result.isCompanyTerrorismSponsor, isTrue);
      expect(result.kseItem, isNotNull);
      expect(result.kseItem?.hasDetails, isTrue);
      expect(result.kseItem?.companyName, equals('Mondelez - Nabisco'));
      expect(
        result.kseItem?.about?.getTextForLanguage(Language.uk),
        equals('Mondelez International description...'),
      );
    });
  });
}

class _TestSponsor implements TerrorismSponsor {
  const _TestSponsor({
    required this.id,
    required this.status,
    required this.name,
    required this.brands,
    this.country = '',
    this.description = '',
    this.action = '',
    this.websiteUrl = '',
  });

  @override
  final String id;
  @override
  final String status;
  @override
  final String name;
  @override
  final String brands;
  @override
  final String country;
  @override
  final String description;
  @override
  final String action;
  @override
  final String websiteUrl;
}
