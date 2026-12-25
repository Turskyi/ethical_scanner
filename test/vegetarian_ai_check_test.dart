import 'package:entities/entities.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interface_adapters/interface_adapters.dart';
import 'package:use_cases/use_cases.dart';

import 'fake_product_info_gateway.dart';

void main() {
  group('AiVegetarianCheckResponse tests', () {
    test('fromJson correctly parses valid JSON object', () {
      final Map<String, Object?> json = <String, Object?>{
        'isVegetarian': true,
        'confidence': 'high',
        'reason': 'All ingredients are plant-based.',
        'provider': 'Groq',
        'model': 'qwen/qwen3.8-27b',
      };

      final AiVegetarianCheckResponse response =
          AiVegetarianCheckResponse.fromJson(json);

      expect(response.isVegetarian, isTrue);
      expect(response.confidence, equals('high'));
      expect(response.reason, equals('All ingredients are plant-based.'));
      expect(response.provider, equals('Groq'));
      expect(response.model, equals('qwen/qwen3.8-27b'));
    });

    test('fromJson throws FormatException on invalid JSON', () {
      final Map<String, Object?> json = <String, Object?>{
        'isVegetarian': 'not_a_bool',
        'reason': 123,
      };

      expect(
        () => AiVegetarianCheckResponse.fromJson(json),
        throwsFormatException,
      );
    });
  });

  group('Vegetarian UseCases tests', () {
    late FakeProductInfoGateway fakeGateway;
    late CheckVegetarianUseCase checkVegetarianUseCase;
    late AddVegetarianLabelUseCase addVegetarianLabelUseCase;
    late AddNonVegetarianLabelUseCase addNonVegetarianLabelUseCase;

    setUp(() {
      fakeGateway = const FakeProductInfoGateway();
      checkVegetarianUseCase = CheckVegetarianUseCase(fakeGateway);
      addVegetarianLabelUseCase = AddVegetarianLabelUseCase(fakeGateway);
      addNonVegetarianLabelUseCase = AddNonVegetarianLabelUseCase(fakeGateway);
    });

    test('CheckVegetarianUseCase returns response from gateway', () async {
      const CheckVegetarianParams params = CheckVegetarianParams(
        ingredients: 'Water, Sugar, Lemon Juice',
        barcode: '1234567890123',
        language: Language.en,
      );

      final AiVegetarianCheckResponse response = await checkVegetarianUseCase(
        params,
      );

      expect(response.isVegetarian, isTrue);
      expect(response.reason, equals('Fake reasoning'));
    });

    test('AddVegetarianLabelUseCase executes without error', () async {
      await expectLater(addVegetarianLabelUseCase('1234567890123'), completes);
    });

    test('AddNonVegetarianLabelUseCase executes without error', () async {
      await expectLater(
        addNonVegetarianLabelUseCase('1234567890123'),
        completes,
      );
    });
  });

  group('HomePresenter AI Vegetarian Check emoji handling tests', () {
    late RecordingProductInfoGateway gateway;
    late FakeSettingsGateway settingsGateway;
    late HomePresenter presenter;

    setUp(() {
      gateway = RecordingProductInfoGateway(
        offProduct: const ProductInfo(
          barcode: '7441019900043',
          name: 'Pineapple',
          ingredientList: <String>['🍍'],
        ),
      );
      settingsGateway = const FakeSettingsGateway();

      presenter = HomePresenter(
        GetProductInfoUseCase(gateway),
        SavePrecipitationStateUseCase(settingsGateway),
        GetPrecipitationStateUseCase(settingsGateway),
        SaveLanguageUseCase(settingsGateway),
        GetLanguageUseCase(settingsGateway),
        checkVegetarianUseCase: CheckVegetarianUseCase(gateway),
        addVegetarianLabelUseCase: AddVegetarianLabelUseCase(gateway),
        addNonVegetarianLabelUseCase: AddNonVegetarianLabelUseCase(gateway),
        saveNonFoodProductUseCase: SaveNonFoodProductUseCase(gateway),
        updateProductDetailsUseCase: UpdateProductDetailsUseCase(gateway),
        addOriginUseCase: AddOriginUseCase(gateway),
      );
    });

    tearDown(() {
      presenter.close();
    });

    test(
      'translates emoji-only ingredients to English word instead of using product name',
      () async {
        presenter.add(
          const ShowProductInfoEvent(
            ProductInfo(
              barcode: '7441019900043',
              name: 'Costco',
              ingredientList: <String>['🍍'],
            ),
          ),
        );

        await expectLater(
          presenter.stream,
          emitsThrough(isA<LoadedProductInfoState>()),
        );

        presenter.add(
          const CheckVegetarianWithAiEvent(
            ingredients: '🍍',
            barcode: '7441019900043',
          ),
        );

        await expectLater(
          presenter.stream,
          emitsThrough(isA<VegetarianCheckSuccessState>()),
        );

        expect(gateway.lastCheckedIngredients, equals('pineapple'));
      },
    );

    test('translates emojis in mixed ingredients text', () async {
      presenter.add(
        const ShowProductInfoEvent(
          ProductInfo(
            barcode: '7441019900043',
            name: 'Costco',
            ingredientList: <String>['🍍'],
          ),
        ),
      );

      await expectLater(
        presenter.stream,
        emitsThrough(isA<LoadedProductInfoState>()),
      );

      presenter.add(
        const CheckVegetarianWithAiEvent(
          ingredients: 'Pineapple 🍍, Sugar 🍬',
          barcode: '7441019900043',
        ),
      );

      await expectLater(
        presenter.stream,
        emitsThrough(isA<VegetarianCheckSuccessState>()),
      );

      expect(
        gateway.lastCheckedIngredients,
        equals('Pineapple pineapple, Sugar candy'),
      );
    });
  });
}

class FakeSettingsGateway implements SettingsGateway {
  const FakeSettingsGateway();

  @override
  String getLanguageIsoCode() => 'en';

  @override
  bool getPrecipitationState() => false;

  @override
  bool getSoundPreference() => true;

  @override
  Future<bool> saveLanguageIsoCodeAsFuture(String languageIsoCode) async =>
      true;

  @override
  Future<bool> savePrecipitationStateAsFuture(
    bool isPrecipitationFalling,
  ) async => true;

  @override
  Future<bool> saveSoundPreferenceAsFuture(bool isSoundOn) async => true;
}

class RecordingProductInfoGateway extends FakeProductInfoGateway {
  RecordingProductInfoGateway({super.offProduct});

  String? lastCheckedIngredients;

  @override
  Future<AiVegetarianCheckResponse> checkVegetarianWithAi({
    required String ingredients,
    required String barcode,
    required Language language,
  }) async {
    lastCheckedIngredients = ingredients;
    return const AiVegetarianCheckResponse(
      isVegetarian: true,
      confidence: 'high',
      reason: 'Fake reasoning',
      provider: 'Fake',
      model: 'fake-model',
    );
  }
}
