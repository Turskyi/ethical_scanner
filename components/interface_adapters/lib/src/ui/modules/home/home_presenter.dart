import 'dart:async';
import 'dart:io';

import 'package:bloc/bloc.dart';
import 'package:entities/entities.dart';
import 'package:feedback/feedback.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_email_sender/flutter_email_sender.dart';
import 'package:flutter_translate/flutter_translate.dart';
import 'package:interface_adapters/interface_adapters.dart' as constants;
import 'package:interface_adapters/src/error_message_extractor.dart';
import 'package:interface_adapters/src/ui/res/values/constants.dart';
import 'package:interface_adapters/src/ui/res/values/country_localizer.dart';
import 'package:interface_adapters/src/ui/res/values/reported_origin_localizer.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:use_cases/use_cases.dart';

part 'home_event.dart';
part 'home_view_model.dart';

class HomePresenter extends Bloc<HomeEvent, HomeViewModel> {
  HomePresenter(
    this._getProductInfoUseCase,
    this._savePrecipitationStateUseCase,
    this._getPrecipitationStateUseCase,
    this._saveLanguageUseCase,
    this._getLanguageUseCase, {
    required UseCase<Future<AiVegetarianCheckResponse>, CheckVegetarianParams>
    checkVegetarianUseCase,
    required UseCase<Future<void>, String> addVegetarianLabelUseCase,
    required UseCase<Future<void>, String> addNonVegetarianLabelUseCase,
    required UseCase<Future<void>, String> saveNonFoodProductUseCase,
    required UseCase<Future<void>, UpdateProductDetailsParams>
    updateProductDetailsUseCase,
    required UseCase<Future<void>, AddOriginParams> addOriginUseCase,
  }) : _checkVegetarianUseCase = checkVegetarianUseCase,
       _addVegetarianLabelUseCase = addVegetarianLabelUseCase,
       _addNonVegetarianLabelUseCase = addNonVegetarianLabelUseCase,
       _saveNonFoodProductUseCase = saveNonFoodProductUseCase,
       _updateProductDetailsUseCase = updateProductDetailsUseCase,
       _addOriginUseCase = addOriginUseCase,
       super(LoadingHomeState(language: _getLanguageUseCase.call())) {
    on<LoadHomeEvent>(_onLoadHomeEvent);

    on<ClearProductInfoEvent>(_onClearProductInfoEvent);

    on<NavigateToScanViewEvent>(_onNavigateToScanViewEvent);

    on<ShowProductInfoEvent>(_onShowProductInfoEvent);

    on<LaunchUrlEvent>(_handleLaunchUrl);

    on<PrecipitationToggleEvent>(_togglePrecipitationSetting);

    on<SnapIngredientsEvent>(_startPhotoMaker);

    on<EditIngredientsEvent>(_startIngredientsEditor);

    on<ChangeLanguageEvent>(_changeLanguage);

    on<BugReportPressedEvent>(_onFeedbackRequested);

    on<SubmitFeedbackEvent>(_sendUserFeedback);

    on<HomeErrorEvent>(_handleError);

    on<CheckVegetarianWithAiEvent>(_onCheckVegetarianWithAi);

    on<ContributeVegetarianLabelEvent>(_onContributeVegetarianLabel);

    on<ContributeNonVegetarianLabelEvent>(_onContributeNonVegetarianLabel);

    on<MarkAsNonFoodProductEvent>(_onMarkAsNonFoodProduct);

    on<UpdateProductDetailsEvent>(_onUpdateProductDetails);

    on<AddOriginEvent>(_onAddOrigin);
  }

  final UseCase<Future<ProductInfo>, LocalizedCode> _getProductInfoUseCase;
  final UseCase<Future<bool>, bool> _savePrecipitationStateUseCase;
  final UseCase<bool, Null> _getPrecipitationStateUseCase;
  final UseCase<Future<bool>, String> _saveLanguageUseCase;
  final UseCase<Language, Object?> _getLanguageUseCase;
  final UseCase<Future<AiVegetarianCheckResponse>, CheckVegetarianParams>
  _checkVegetarianUseCase;
  final UseCase<Future<void>, String> _addVegetarianLabelUseCase;
  final UseCase<Future<void>, String> _addNonVegetarianLabelUseCase;
  final UseCase<Future<void>, String> _saveNonFoodProductUseCase;
  final UseCase<Future<void>, UpdateProductDetailsParams>
  _updateProductDetailsUseCase;
  final UseCase<Future<void>, AddOriginParams> _addOriginUseCase;

  FutureOr<void> _handleError(
    HomeErrorEvent event,
    Emitter<HomeViewModel> emit,
  ) {
    emit(
      HomeErrorState(
        errorMessage: event.error,
        language: _getLanguageUseCase.call(),
      ),
    );
  }

  FutureOr<void> _changeLanguage(
    ChangeLanguageEvent event,
    Emitter<HomeViewModel> emit,
  ) async {
    final Language language = event.language;
    if (language != state.language) {
      final bool isSaved = await _saveLanguageUseCase.call(
        language.isoLanguageCode,
      );
      if (isSaved && state is ReadyToScanState) {
        emit((state as ReadyToScanState).copyWith(language: language));
      } else {
        emit(LoadingHomeState(language: _getLanguageUseCase.call()));
      }
    }
  }

  FutureOr<void> _startPhotoMaker(
    SnapIngredientsEvent _,
    Emitter<HomeViewModel> emit,
  ) {
    if (state is ProductInfoState) {
      final ProductInfoState productInfoState = state as ProductInfoState;
      emit(
        PhotoMakerState(
          productInfo: productInfoState.productInfo,
          language: state.language,
          isSeasonalEffectEnabled: state.isSeasonalEffectEnabled,
        ),
      );
    }
  }

  FutureOr<void> _startIngredientsEditor(
    EditIngredientsEvent _,
    Emitter<HomeViewModel> emit,
  ) {
    if (state is ProductInfoState) {
      final ProductInfoState productInfoState = state as ProductInfoState;
      emit(
        IngredientsEditorState(
          productInfo: productInfoState.productInfo,
          language: state.language,
          isSeasonalEffectEnabled: state.isSeasonalEffectEnabled,
        ),
      );
    }
  }

  FutureOr<void> _togglePrecipitationSetting(
    PrecipitationToggleEvent _,
    Emitter<HomeViewModel> emit,
  ) async {
    if (state is ReadyToScanState) {
      final bool toggledValue =
          !(state as ReadyToScanState).isSeasonalEffectEnabled;
      final bool isSaved = await _savePrecipitationStateUseCase.call(
        toggledValue,
      );
      if (isSaved) {
        emit(
          (state as ReadyToScanState).copyWith(
            isSeasonalEffectEnabled: toggledValue,
          ),
        );
      } else {
        emit(LoadingHomeState(language: _getLanguageUseCase.call()));
      }
    }
  }

  FutureOr<void> _handleLaunchUrl(
    LaunchUrlEvent event,
    Emitter<HomeViewModel> emit,
  ) async {
    final Uri url = Uri.parse(event.uri);
    if (!await launchUrl(url)) {
      emit(
        HomeErrorState(
          language: _getLanguageUseCase.call(),
          errorMessage: '${translate('could_not_launch')} $url',
        ),
      );
    }
  }

  FutureOr<void> _onClearProductInfoEvent(
    ClearProductInfoEvent event,
    Emitter<HomeViewModel> emit,
  ) {
    emit(
      ReadyToScanState(
        language: event.language,
        isSeasonalEffectEnabled: state.isSeasonalEffectEnabled,
      ),
    );
  }

  FutureOr<void> _onLoadHomeEvent(
    LoadHomeEvent _,
    Emitter<HomeViewModel> emit,
  ) {
    emit(
      ReadyToScanState(
        isSeasonalEffectEnabled: _getPrecipitationStateUseCase.call(),
        language: _getLanguageUseCase.call(),
      ),
    );
  }

  FutureOr<void> _onNavigateToScanViewEvent(
    NavigateToScanViewEvent _,
    Emitter<HomeViewModel> emit,
  ) {
    if (state is ReadyToScanState) {
      final ReadyToScanState readyToScanState = state as ReadyToScanState;
      emit(
        ScanState(
          language: readyToScanState.language,
          isSeasonalEffectEnabled: readyToScanState.isSeasonalEffectEnabled,
        ),
      );
    }
  }

  FutureOr<void> _onShowProductInfoEvent(
    ShowProductInfoEvent event,
    Emitter<HomeViewModel> emit,
  ) async {
    // The `productInfo` variable is intentionally kept mutable here.
    // Making it `final` would require additional variables and complexity
    // to handle reassignment, which would reduce the readability and
    // simplicity of the code.
    ProductInfo productInfo = event.productInfo;
    final Map<ProductInfoType, String> modifiableProductInfo =
        Map<ProductInfoType, String>.from(<ProductInfoType, String>{
          ProductInfoType.code: productInfo.barcode,
        });

    emit(
      LoadingProductInfoState(
        productInfoMap: modifiableProductInfo,
        language: productInfo.language,
        isSeasonalEffectEnabled: state.isSeasonalEffectEnabled,
      ),
    );

    try {
      if (_isWebsite(productInfo.barcode)) {
        modifiableProductInfo[ProductInfoType.website] = productInfo.barcode;
      } else {
        modifiableProductInfo[ProductInfoType.code] = productInfo.barcode;
        if (state is LoadingProductInfoState) {
          final LoadingProductInfoState loadingState =
              state as LoadingProductInfoState;
          emit(loadingState.copyWith(productInfoMap: modifiableProductInfo));
        }

        productInfo = productInfo.ingredientList.isEmpty
            ? await _getProductInfoUseCase.call(
                LocalizedCode(
                  code: productInfo.barcode,
                  language: productInfo.language,
                ),
              )
            : productInfo;
        if (productInfo.name.isNotEmpty) {
          modifiableProductInfo[ProductInfoType.productName] = productInfo.name;
          if (state is LoadingProductInfoState) {
            final LoadingProductInfoState loadingState =
                state as LoadingProductInfoState;
            emit(loadingState.copyWith(productInfoMap: modifiableProductInfo));
          }
        }

        if (productInfo.origin.isNotEmpty) {
          modifiableProductInfo[ProductInfoType.originCountry] =
              CountryLocalizer.localizeOrigin(
                productInfo.origin,
                localeCode: productInfo.language.isoLanguageCode,
              );
          if (state is LoadingProductInfoState) {
            final LoadingProductInfoState loadingState =
                state as LoadingProductInfoState;
            emit(loadingState.copyWith(productInfoMap: modifiableProductInfo));
          }
        }

        if (productInfo.gs1CountryCodes.isNotEmpty) {
          final String localizedCountries = productInfo.gs1CountryCodes
              .map((IsoCountry c) => c.localizedName(productInfo.language))
              .join(' / ');
          modifiableProductInfo[ProductInfoType.gs1Country] =
              localizedCountries;
          if (state is LoadingProductInfoState) {
            final LoadingProductInfoState loadingState =
                state as LoadingProductInfoState;
            emit(loadingState.copyWith(productInfoMap: modifiableProductInfo));
          }
        } else if (productInfo.gs1Country.isNotEmpty) {
          modifiableProductInfo[ProductInfoType.gs1Country] =
              productInfo.gs1Country;
          if (state is LoadingProductInfoState) {
            final LoadingProductInfoState loadingState =
                state as LoadingProductInfoState;
            emit(loadingState.copyWith(productInfoMap: modifiableProductInfo));
          }
        }

        if (productInfo.reportedOrigin.isNotEmpty) {
          modifiableProductInfo[ProductInfoType.reportedOrigin] =
              ReportedOriginLocalizer.getLocalizedName(
                productInfo.reportedOrigin,
                language: productInfo.language,
              );
          if (state is LoadingProductInfoState) {
            final LoadingProductInfoState loadingState =
                state as LoadingProductInfoState;
            emit(loadingState.copyWith(productInfoMap: modifiableProductInfo));
          }
        }

        if (productInfo.brand.isNotEmpty) {
          modifiableProductInfo[ProductInfoType.brand] = productInfo.brand;
          if (state is LoadingProductInfoState) {
            final LoadingProductInfoState loadingState =
                state as LoadingProductInfoState;
            emit(loadingState.copyWith(productInfoMap: modifiableProductInfo));
          }
        }

        if (productInfo.isCompanyTerrorismSponsor) {
          final String brand = productInfo.brand.trim();
          modifiableProductInfo[ProductInfoType.companyTerrorismSponsor] =
              brand.isEmpty
              ? translate('product_info.still_operating_unnamed')
              : translate(
                  'product_info.still_operating',
                  args: <String, Object?>{kBrandParameter: brand},
                );
          if (state is LoadingProductInfoState) {
            final LoadingProductInfoState loadingState =
                state as LoadingProductInfoState;
            emit(loadingState.copyWith(productInfoMap: modifiableProductInfo));
          }
        }

        if (productInfo.isFromRussia || productInfo.isFromBelarus) {
          modifiableProductInfo[ProductInfoType.countryTerrorismSponsor] =
              translate('yes');
          if (state is LoadingProductInfoState) {
            final LoadingProductInfoState loadingState =
                state as LoadingProductInfoState;
            emit(loadingState.copyWith(productInfoMap: modifiableProductInfo));
          }
        }

        if (productInfo.vegetarian != Vegetarian.unknown) {
          modifiableProductInfo[ProductInfoType.isVegetarian] =
              productInfo.vegetarian == Vegetarian.positive
              ? translate('yes')
              : translate('no');
          if (state is LoadingProductInfoState) {
            final LoadingProductInfoState loadingState =
                state as LoadingProductInfoState;
            emit(loadingState.copyWith(productInfoMap: modifiableProductInfo));
          }
        }

        if (productInfo.vegan != Vegan.unknown) {
          modifiableProductInfo[ProductInfoType.isVegan] =
              productInfo.vegan == Vegan.positive
              ? translate('yes')
              : translate('no');
          if (state is LoadingProductInfoState) {
            final LoadingProductInfoState loadingState =
                state as LoadingProductInfoState;
            emit(loadingState.copyWith(productInfoMap: modifiableProductInfo));
          }
        }

        if (productInfo.packaging.isNotEmpty) {
          modifiableProductInfo[ProductInfoType.packaging] =
              productInfo.packaging;
          if (state is LoadingProductInfoState) {
            final LoadingProductInfoState loadingState =
                state as LoadingProductInfoState;
            emit(loadingState.copyWith(productInfoMap: modifiableProductInfo));
          }
        }

        final StringBuffer stringBuffer = StringBuffer();
        for (final String ingredient in productInfo.ingredientList) {
          stringBuffer.write(ingredient);
          if (ingredient != productInfo.ingredientList.last) {
            stringBuffer.write(', ');
          }
        }

        if (productInfo.hasIngredients) {
          final String ingredientsText = stringBuffer.toString();

          modifiableProductInfo[ProductInfoType.ingredients] = ingredientsText;
        }

        if (state is LoadingProductInfoState) {
          final LoadingProductInfoState loadingState =
              state as LoadingProductInfoState;
          emit(loadingState.copyWith(productInfoMap: modifiableProductInfo));
        }

        if (productInfo.website.isNotEmpty) {
          modifiableProductInfo[ProductInfoType.website] = productInfo.website;
          if (state is LoadingProductInfoState) {
            final LoadingProductInfoState loadingState =
                state as LoadingProductInfoState;
            emit(loadingState.copyWith(productInfoMap: modifiableProductInfo));
          }
        }
        if (productInfo.infoAi.isNotEmpty) {
          modifiableProductInfo[ProductInfoType.countryAi] = productInfo.infoAi;
          if (state is LoadingProductInfoState) {
            final LoadingProductInfoState loadingState =
                state as LoadingProductInfoState;
            emit(loadingState.copyWith(productInfoMap: modifiableProductInfo));
          }
        }
      }
    } catch (exception) {
      if (exception is FormatException && exception.source is String) {
        modifiableProductInfo[ProductInfoType.error] = extractErrorMessage(
          exception.source,
        );
      } else {
        modifiableProductInfo[ProductInfoType.error] = '$exception';
      }
      if (state is LoadingProductInfoState) {
        final LoadingProductInfoState loadingState =
            state as LoadingProductInfoState;
        emit(loadingState.copyWith(productInfoMap: modifiableProductInfo));
      }
    } finally {
      emit(
        LoadedProductInfoState(
          isSeasonalEffectEnabled: state.isSeasonalEffectEnabled,
          language: state.language,
          productInfoMap: modifiableProductInfo,
          productInfo: productInfo,
        ),
      );
    }
  }

  FutureOr<void> _onFeedbackRequested(
    BugReportPressedEvent _,
    Emitter<HomeViewModel> emit,
  ) {
    if (state is LoadedProductInfoState) {
      final LoadedProductInfoState viewModel = state as LoadedProductInfoState;
      emit(
        FeedbackState(
          productInfoMap: viewModel.productInfoMap,
          productInfo: viewModel.productInfo,
          language: viewModel.language,
          isSeasonalEffectEnabled: viewModel.isSeasonalEffectEnabled,
        ),
      );
    }
  }

  FutureOr<void> _sendUserFeedback(
    SubmitFeedbackEvent event,
    Emitter<HomeViewModel> emit,
  ) async {
    final UserFeedback feedback = event.feedback;
    try {
      final PackageInfo packageInfo = await PackageInfo.fromPlatform();

      final String platform = kIsWeb
          ? 'Web'
          : switch (defaultTargetPlatform) {
              TargetPlatform.android => 'Android',
              TargetPlatform.iOS => 'iOS',
              TargetPlatform.macOS => 'macOS',
              TargetPlatform.windows => 'Windows',
              TargetPlatform.linux => 'Linux',
              _ => 'Unknown',
            };

      final Map<String, Object?>? extra = feedback.extra;
      final Object? rating = extra?['rating'];
      final Object? type = extra?['feedback_type'];

      final bool isFeedbackType = type is FeedbackType;
      final bool isFeedbackRating = rating is FeedbackRating;
      // Construct the feedback text with details from `extra'.
      final StringBuffer feedbackBody = StringBuffer()
        ..writeln(
          '${isFeedbackType ? translate('feedback_type') : ''}:'
          ' ${isFeedbackType ? type.value : ''}',
        )
        ..writeln()
        ..writeln(feedback.text)
        ..writeln()
        ..writeln(
          '${isFeedbackRating ? translate('rating') : ''}'
          '${isFeedbackRating ? ':' : ''}'
          ' ${isFeedbackRating ? rating.value : ''}',
        )
        ..writeln()
        ..writeln('${translate('app_id')}: ${packageInfo.packageName}')
        ..writeln('${translate('app_version')}: ${packageInfo.version}')
        ..writeln('${translate('build_number')}: ${packageInfo.buildNumber}')
        ..writeln()
        ..writeln('${translate('platform')}: $platform')
        ..writeln();
      if (kIsWeb || Platform.isMacOS) {
        final Uri emailLaunchUri = Uri(
          scheme: kMailToScheme,
          path: kSupportEmail,
          queryParameters: <String, Object?>{
            kSubjectParameter:
                '${translate('app_feedback')}: ${packageInfo.appName}',
            kBodyParameter: feedbackBody.toString(),
          },
        );
        try {
          if (await canLaunchUrl(emailLaunchUri)) {
            await launchUrl(emailLaunchUri);
          } else {
            throw 'Could not launch email with url_launcher.';
          }
        } catch (urlLauncherError, urlLauncherStackTrace) {
          final String urlLauncherErrorMessage =
              'Error launching email via url_launcher: $urlLauncherError';
          debugPrint(
            '$urlLauncherErrorMessage\nStackTrace: $urlLauncherStackTrace',
          );
          _emitFeedbackFailure(emit, translate('unexpected_error'));
        }
      } else {
        final String screenshotFilePath = await _writeImageToStorage(
          feedback.screenshot,
        );
        final Email email = Email(
          subject: '${translate('app_feedback')}: ${packageInfo.appName}',
          body: feedbackBody.toString(),
          recipients: <String>[kSupportEmail],
          attachmentPaths: <String>[screenshotFilePath],
        );
        try {
          await FlutterEmailSender.send(email);
        } catch (e, stackTrace) {
          debugPrint(
            'Warning: an error occurred in $this: $e;\nStackTrace: $stackTrace',
          );
          _emitFeedbackFailure(emit, translate('unexpected_error'));
        }
      }
    } catch (e, stackTrace) {
      debugPrint('SettingsErrorEvent: $e\nStackTrace: $stackTrace');
      _emitFeedbackFailure(emit, translate('unexpected_error'));
    }
  }

  void _emitFeedbackFailure(Emitter<HomeViewModel> emit, String errorMessage) {
    final HomeViewModel currentState = state;
    if (currentState is LoadedProductInfoState) {
      emit(
        FeedbackFailed(
          language: currentState.language,
          errorMessage: errorMessage,
          productInfoMap: currentState.productInfoMap,
          productInfo: currentState.productInfo,
          isSeasonalEffectEnabled: currentState.isSeasonalEffectEnabled,
        ),
      );
    } else {
      emit(
        HomeErrorState(
          language: currentState.language,
          errorMessage: errorMessage,
        ),
      );
    }
  }

  bool _isWebsite(String input) {
    // Regular expression for URL validation.
    final RegExp regex = RegExp(
      r'^(http:\/\/www\.|https:\/\/www\.|http:\/\/|https:\/\/)?[a-z0-9]+([\-\.]'
      r'{1}[a-z0-9]+)*\.[a-z]{2,5}(:[0-9]{1,5})?(\/.*)?$',
    );
    return regex.hasMatch(input);
  }

  Future<String> _writeImageToStorage(Uint8List feedbackScreenshot) async {
    final Directory output = await getTemporaryDirectory();
    final String screenshotFilePath = '${output.path}/feedback.png';
    final File screenshotFile = File(screenshotFilePath);
    await screenshotFile.writeAsBytes(feedbackScreenshot);
    return screenshotFilePath;
  }

  FutureOr<void> _onCheckVegetarianWithAi(
    CheckVegetarianWithAiEvent event,
    Emitter<HomeViewModel> emit,
  ) async {
    final HomeViewModel currentState = state;
    if (currentState is LoadedProductInfoState) {
      emit(
        AnalyzingIngredientsState(
          language: currentState.language,
          productInfoMap: currentState.productInfoMap,
          productInfo: currentState.productInfo,
          isSeasonalEffectEnabled: currentState.isSeasonalEffectEnabled,
        ),
      );
      try {
        final String ingredientsToSubmit = _getPrintableIngredientsText(
          ingredients: event.ingredients,
          productName: currentState.productInfo.name,
        );
        final AiVegetarianCheckResponse response = await _checkVegetarianUseCase
            .call(
              CheckVegetarianParams(
                ingredients: ingredientsToSubmit,
                barcode: event.barcode,
                language: currentState.language,
              ),
            );
        emit(
          VegetarianCheckSuccessState(
            response: response,
            language: currentState.language,
            productInfoMap: currentState.productInfoMap,
            productInfo: currentState.productInfo,
            isSeasonalEffectEnabled: currentState.isSeasonalEffectEnabled,
          ),
        );
      } catch (error) {
        emit(
          ActionErrorState(
            errorMessage: '$error',
            language: currentState.language,
            productInfoMap: currentState.productInfoMap,
            productInfo: currentState.productInfo,
            isSeasonalEffectEnabled: currentState.isSeasonalEffectEnabled,
          ),
        );
      }
    }
  }

  String _getPrintableIngredientsText({
    required String ingredients,
    required String productName,
  }) {
    String translated = ingredients;
    for (final MapEntry<String, String> entry in _emojiToWordMap.entries) {
      if (translated.contains(entry.key)) {
        translated = translated.replaceAll(entry.key, ' ${entry.value} ');
      }
    }

    final RegExp emojiRegex = RegExp(
      '[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
      unicode: true,
    );
    final RegExp letterOrDigitRegex = RegExp(r'[\p{L}\p{N}]', unicode: true);

    final String cleanedIngredients = translated
        .replaceAll(emojiRegex, '')
        .replaceAll(RegExp(r'\s+,\s*'), ', ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (letterOrDigitRegex.hasMatch(cleanedIngredients)) {
      return cleanedIngredients;
    } else {
      final String cleanedProductName = productName
          .replaceAll(emojiRegex, '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (letterOrDigitRegex.hasMatch(cleanedProductName)) {
        return cleanedProductName;
      } else {
        if (cleanedIngredients.isNotEmpty) {
          return cleanedIngredients;
        } else if (cleanedProductName.isNotEmpty) {
          return cleanedProductName;
        } else {
          return ingredients;
        }
      }
    }
  }

  FutureOr<void> _onContributeVegetarianLabel(
    ContributeVegetarianLabelEvent event,
    Emitter<HomeViewModel> emit,
  ) async {
    if (state is LoadedProductInfoState) {
      final LoadedProductInfoState current = state as LoadedProductInfoState;
      emit(
        SavingLabelState(
          language: current.language,
          productInfoMap: current.productInfoMap,
          productInfo: current.productInfo,
          isSeasonalEffectEnabled: current.isSeasonalEffectEnabled,
        ),
      );
      try {
        await _addVegetarianLabelUseCase.call(event.barcode);
        final ProductInfo updatedInfo = current.productInfo.copyWith(
          vegetarian: Vegetarian.positive,
        );
        final Map<ProductInfoType, String> updatedMap =
            Map<ProductInfoType, String>.from(current.productInfoMap);
        updatedMap[ProductInfoType.isVegetarian] = translate('yes');

        emit(
          VegetarianLabelContributedState(
            language: current.language,
            productInfoMap: updatedMap,
            productInfo: updatedInfo,
            isSeasonalEffectEnabled: current.isSeasonalEffectEnabled,
          ),
        );
      } catch (error) {
        emit(
          ActionErrorState(
            errorMessage: '$error',
            language: current.language,
            productInfoMap: current.productInfoMap,
            productInfo: current.productInfo,
            isSeasonalEffectEnabled: current.isSeasonalEffectEnabled,
          ),
        );
      }
    }
  }

  FutureOr<void> _onContributeNonVegetarianLabel(
    ContributeNonVegetarianLabelEvent event,
    Emitter<HomeViewModel> emit,
  ) async {
    if (state is LoadedProductInfoState) {
      final LoadedProductInfoState current = state as LoadedProductInfoState;
      emit(
        SavingLabelState(
          language: current.language,
          productInfoMap: current.productInfoMap,
          productInfo: current.productInfo,
          isSeasonalEffectEnabled: current.isSeasonalEffectEnabled,
        ),
      );
      try {
        await _addNonVegetarianLabelUseCase.call(event.barcode);
        final ProductInfo updatedInfo = current.productInfo.copyWith(
          vegetarian: Vegetarian.negative,
        );
        final Map<ProductInfoType, String> updatedMap =
            Map<ProductInfoType, String>.from(current.productInfoMap);
        updatedMap[ProductInfoType.isVegetarian] = translate('no');

        emit(
          NonVegetarianLabelContributedState(
            language: current.language,
            productInfoMap: updatedMap,
            productInfo: updatedInfo,
            isSeasonalEffectEnabled: current.isSeasonalEffectEnabled,
          ),
        );
      } catch (error) {
        emit(
          ActionErrorState(
            errorMessage: '$error',
            language: current.language,
            productInfoMap: current.productInfoMap,
            productInfo: current.productInfo,
            isSeasonalEffectEnabled: current.isSeasonalEffectEnabled,
          ),
        );
      }
    }
  }

  FutureOr<void> _onMarkAsNonFoodProduct(
    MarkAsNonFoodProductEvent event,
    Emitter<HomeViewModel> emit,
  ) async {
    if (state is LoadedProductInfoState) {
      final LoadedProductInfoState current = state as LoadedProductInfoState;
      emit(
        MarkingNonFoodState(
          language: current.language,
          productInfoMap: current.productInfoMap,
          productInfo: current.productInfo,
          isSeasonalEffectEnabled: current.isSeasonalEffectEnabled,
        ),
      );
      try {
        await _saveNonFoodProductUseCase.call(event.barcode);
        final ProductInfo updatedInfo = current.productInfo.copyWith(
          categoryTags: <String>['en:non-food'],
          responseType: ProductResponseType.nonFoodProduct,
        );
        final Map<ProductInfoType, String> updatedMap =
            Map<ProductInfoType, String>.from(current.productInfoMap);
        updatedMap.remove(ProductInfoType.ingredients);

        emit(
          NonFoodProductMarkedState(
            language: current.language,
            productInfoMap: updatedMap,
            productInfo: updatedInfo,
            isSeasonalEffectEnabled: current.isSeasonalEffectEnabled,
          ),
        );
      } catch (error) {
        emit(
          ActionErrorState(
            errorMessage: '$error',
            language: current.language,
            productInfoMap: current.productInfoMap,
            productInfo: current.productInfo,
            isSeasonalEffectEnabled: current.isSeasonalEffectEnabled,
          ),
        );
      }
    }
  }

  FutureOr<void> _onUpdateProductDetails(
    UpdateProductDetailsEvent event,
    Emitter<HomeViewModel> emit,
  ) async {
    if (state is LoadedProductInfoState) {
      final LoadedProductInfoState current = state as LoadedProductInfoState;
      emit(
        UpdatingProductDetailsState(
          language: current.language,
          productInfoMap: current.productInfoMap,
          productInfo: current.productInfo,
          isSeasonalEffectEnabled: current.isSeasonalEffectEnabled,
        ),
      );
      try {
        await _updateProductDetailsUseCase.call(
          UpdateProductDetailsParams(
            barcode: event.barcode,
            productName: event.productName,
            canHaveIngredients: event.canHaveIngredients,
          ),
        );
        final ProductInfo updatedInfo = current.productInfo.copyWith(
          name: event.productName,
          categoryTags: event.canHaveIngredients
              ? current.productInfo.categoryTags
              : <String>[constants.nonFoodCategoryTag],
          responseType: event.canHaveIngredients
              ? ProductResponseType.openFoodFacts
              : ProductResponseType.nonFoodProduct,
        );
        final Map<ProductInfoType, String> updatedMap =
            Map<ProductInfoType, String>.from(current.productInfoMap);
        if (event.productName.isNotEmpty) {
          updatedMap[ProductInfoType.productName] = event.productName;
        } else {
          updatedMap.remove(ProductInfoType.productName);
        }
        if (event.canHaveIngredients) {
          if (updatedInfo.ingredientList.isNotEmpty) {
            updatedMap[ProductInfoType.ingredients] = updatedInfo.ingredientList
                .join(', ');
          }
        } else {
          updatedMap.remove(ProductInfoType.ingredients);
        }

        emit(
          ProductDetailsUpdatedState(
            language: current.language,
            productInfoMap: updatedMap,
            productInfo: updatedInfo,
            isSeasonalEffectEnabled: current.isSeasonalEffectEnabled,
          ),
        );
      } catch (error) {
        emit(
          ActionErrorState(
            errorMessage: '$error',
            language: current.language,
            productInfoMap: current.productInfoMap,
            productInfo: current.productInfo,
            isSeasonalEffectEnabled: current.isSeasonalEffectEnabled,
          ),
        );
      }
    }
  }

  FutureOr<void> _onAddOrigin(
    AddOriginEvent event,
    Emitter<HomeViewModel> emit,
  ) async {
    if (state is LoadedProductInfoState) {
      final LoadedProductInfoState current = state as LoadedProductInfoState;
      emit(
        UpdatingProductDetailsState(
          language: current.language,
          productInfoMap: current.productInfoMap,
          productInfo: current.productInfo,
          isSeasonalEffectEnabled: current.isSeasonalEffectEnabled,
        ),
      );
      try {
        await _addOriginUseCase.call(
          AddOriginParams(
            barcode: event.barcode,
            origin: event.origin,
            photoPath: event.photoPath,
          ),
        );
        final String localizedOrigin = CountryLocalizer.localizeOrigin(
          event.origin,
          localeCode: current.language.isoLanguageCode,
        );
        final ProductInfo updatedInfo = current.productInfo.copyWith(
          origin: localizedOrigin,
        );
        final Map<ProductInfoType, String> updatedMap =
            Map<ProductInfoType, String>.from(current.productInfoMap);
        updatedMap[ProductInfoType.originCountry] = localizedOrigin;

        emit(
          ProductDetailsUpdatedState(
            language: current.language,
            productInfoMap: updatedMap,
            productInfo: updatedInfo,
            isSeasonalEffectEnabled: current.isSeasonalEffectEnabled,
          ),
        );
      } catch (error) {
        emit(
          ActionErrorState(
            errorMessage: extractErrorMessage(error.toString()),
            language: current.language,
            productInfoMap: current.productInfoMap,
            productInfo: current.productInfo,
            isSeasonalEffectEnabled: current.isSeasonalEffectEnabled,
          ),
        );
      }
    }
  }
}

const Map<String, String> _emojiToWordMap = <String, String>{
  '🍍': 'pineapple',
  '🍎': 'apple',
  '🍏': 'green apple',
  '🍐': 'pear',
  '🍑': 'peach',
  '🍒': 'cherries',
  '🍓': 'strawberry',
  '🫐': 'blueberries',
  '🥝': 'kiwi',
  '🍇': 'grapes',
  '🍈': 'melon',
  '🍉': 'watermelon',
  '🍊': 'orange',
  '🍋': 'lemon',
  '🍌': 'banana',
  '🥭': 'mango',
  '🍅': 'tomato',
  '🫒': 'olive',
  '🥥': 'coconut',
  '🥑': 'avocado',
  '🍆': 'eggplant',
  '🥔': 'potato',
  '🥕': 'carrot',
  '🌽': 'corn',
  '🌶️': 'chili pepper',
  '🌶': 'chili pepper',
  '🫑': 'bell pepper',
  '🥒': 'cucumber',
  '🥬': 'leafy green',
  '🥦': 'broccoli',
  '🧄': 'garlic',
  '🧅': 'onion',
  '🍄': 'mushroom',
  '🥜': 'peanut',
  '🌰': 'chestnut',
  '🍞': 'bread',
  '🥐': 'croissant',
  '🥖': 'baguette',
  '🫓': 'flatbread',
  '🥨': 'pretzel',
  '🥯': 'bagel',
  '🥞': 'pancake',
  '🧇': 'waffle',
  '🧀': 'cheese',
  '🍖': 'meat',
  '🍗': 'poultry',
  '🥩': 'meat',
  '🥓': 'bacon',
  '🍔': 'hamburger',
  '🍟': 'fries',
  '🍕': 'pizza',
  '🌭': 'hot dog',
  '🥪': 'sandwich',
  '🌮': 'taco',
  '🌯': 'burrito',
  '🫔': 'tamale',
  '🥙': 'flatbread',
  '🧆': 'falafel',
  '🥚': 'egg',
  '🍳': 'egg',
  '🥘': 'stew',
  '🍲': 'soup',
  '🫕': 'fondue',
  '🥣': 'cereal',
  '🥗': 'salad',
  '🍿': 'popcorn',
  '🧈': 'butter',
  '🧂': 'salt',
  '🥫': 'canned food',
  '🍱': 'bento',
  '🍘': 'rice cracker',
  '🍙': 'rice ball',
  '🍚': 'rice',
  '🍛': 'curry',
  '🍜': 'noodles',
  '🍝': 'pasta',
  '🍠': 'sweet potato',
  '🍢': 'oden',
  '🍣': 'sushi',
  '🍤': 'shrimp',
  '🍥': 'fish cake',
  '🥮': 'mooncake',
  '🍡': 'dango',
  '🥟': 'dumpling',
  '🥠': 'fortune cookie',
  '🥡': 'takeout',
  '🦪': 'oyster',
  '🍦': 'ice cream',
  '🍧': 'shaved ice',
  '🍨': 'ice cream',
  '🍩': 'donut',
  '🍪': 'cookie',
  '🎂': 'cake',
  '🍰': 'cake',
  '🧁': 'cupcake',
  '🥧': 'pie',
  '🍫': 'chocolate',
  '🍬': 'candy',
  '🍭': 'lollipop',
  '🍮': 'custard',
  '🍯': 'honey',
  '🍼': 'milk',
  '🥛': 'milk',
  '☕': 'coffee',
  '🫖': 'tea',
  '🍵': 'green tea',
  '🍶': 'sake',
  '🍾': 'champagne',
  '🍷': 'wine',
  '🍸': 'cocktail',
  '🍹': 'tropical drink',
  '🍺': 'beer',
  '🍻': 'beer',
  '🥂': 'champagne',
  '🥃': 'whiskey',
  '🥤': 'soda',
  '🧋': 'boba tea',
  '🧃': 'juice',
  '🧉': 'mate',
  '🧊': 'ice',
  '🌾': 'grain',
  '🌿': 'herb',
  '☘️': 'clover',
  '☘': 'clover',
  '🍀': 'clover',
  '🐟': 'fish',
  '🐠': 'fish',
  '🐡': 'fish',
  '🦐': 'shrimp',
  '🦑': 'squid',
  '🦞': 'lobster',
  '🦀': 'crab',
  '🐮': 'beef',
  '🐷': 'pork',
  '🐔': 'chicken',
  '🐑': 'lamb',
  '🦃': 'turkey',
  '🦆': 'duck',
};
