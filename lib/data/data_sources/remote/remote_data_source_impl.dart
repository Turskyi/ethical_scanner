import 'dart:convert';
import 'dart:io';

import 'package:collection/collection.dart';
import 'package:entities/entities.dart';
import 'package:ethical_scanner/data/data_mappers/language_data_mapper.dart';
import 'package:ethical_scanner/data/data_mappers/product_data_mapper.dart';
import 'package:ethical_scanner/data/data_mappers/product_result_data_mapper.dart';
import 'package:ethical_scanner/res/values/constants.dart' as constants;
import 'package:flutter/foundation.dart';
import 'package:flutter_translate/flutter_translate.dart';
import 'package:http/http.dart';
import 'package:interface_adapters/interface_adapters.dart';
import 'package:openfoodfacts/openfoodfacts.dart';

class RemoteDataSourceImpl implements RemoteDataSource {
  const RemoteDataSourceImpl(this._restClient);

  final RestClient _restClient;

  @override
  Future<ProductInfo> getProductInfoAsFuture(LocalizedCode input) {
    final String code = input.code;
    final Language language = input.language;
    final OpenFoodFactsLanguage openFoodFactsLanguage =
        language.toOpenFoodFactsLanguage;

    return OpenFoodAPIClient.getProductV3(
          ProductQueryConfiguration(
            code,
            language: openFoodFactsLanguage,
            fields: <ProductField>[ProductField.ALL],
            version: ProductQueryVersion.latestVersion,
          ),
        )
        .then((ProductResultV3 result) async {
          final Product? resultProduct = result.product;
          final bool isDifferentProductType =
              result.result?.id ==
              'product_found_with_a_different_product_type';

          if (isDifferentProductType) {
            try {
              final ProductResultV3 opfResult =
                  await OpenFoodAPIClient.getProductV3(
                    ProductQueryConfiguration(
                      code,
                      language: openFoodFactsLanguage,
                      fields: <ProductField>[ProductField.ALL],
                      version: ProductQueryVersion.latestVersion,
                    ),
                    uriHelper: const UriProductHelper(
                      domain: constants.openProductsFactsDomain,
                    ),
                  );

              final Product? opfProduct = opfResult.product;
              if (opfProduct != null && opfResult.hasSuccessfulStatus) {
                final ProductInfo info = opfProduct.toProductInfo(language);
                return info.copyWith(
                  responseType: ProductResponseType.nonFoodProduct,
                );
              }
            } catch (e) {
              debugPrint('Failed to fetch from Open Products Facts: $e');
            }
            return ProductInfo(
              barcode: code,
              responseType: ProductResponseType.nonFoodProduct,
            );
          } else if (resultProduct != null && result.hasSuccessfulStatus) {
            final ProductInfo product = resultProduct.toProductInfo(language);
            return product;
          } else if (result.status == ProductResultV3.statusFailure) {
            if (_isBarcode(code)) {
              return ProductInfo(
                barcode: code,
                responseType: ProductResponseType.barcodeOnly,
              );
            } else if (_isWebsite(code)) {
              return ProductInfo(
                website: code,
                responseType: ProductResponseType.websiteOnly,
              );
            } else if (_isAmazonAsin(code)) {
              return const ProductInfo(
                brand: 'Amazon',
                responseType: ProductResponseType.amazonAsinFallback,
              );
            }
          }
          throw NotFoundException(
            translate(
              'product_info_not_found_for_barcode',
              args: <String, Object?>{'barcode': code},
            ),
          );
        })
        .onError((Object? error, StackTrace stackTrace) {
          debugPrint('Error occurred while fetching product info: $error');
          if (error is SocketException) {
            Error.throwWithStackTrace(error, stackTrace);
          } else {
            throw NotFoundException(
              translate(
                'product_info_not_found_for_barcode',
                args: <String, Object?>{'barcode': code},
              ),
            );
          }
        });
  }

  @override
  Future<List<TerrorismSponsor>> getTerrorismSponsors() {
    return _restClient.getTerrorismSponsors();
  }

  @override
  Future<LeaveRussiaResponse?> getLeaveRussiaInfo({
    required String barcode,
  }) async {
    try {
      final LeaveRussiaResponse? response = await _restClient
          .getLeaveRussiaInfo(barcode: barcode)
          .timeout(const Duration(seconds: 4));
      return response;
    } catch (e) {
      debugPrint('Leave Russia lookup failed or timed out for $barcode: $e');
      return null;
    }
  }

  @override
  Future<AiBarcodeInfoResponse> getInfoFromAiAsFuture({
    required String barcode,
    required Language language,
  }) async {
    final AiBarcodeInfoResponse response = await _restClient.getAiBarcodeInfo(
      AiBarcodeInfoRequest(
        barcode: barcode,
        language: language.isoLanguageCode,
      ),
    );
    if (response.info.trim().isNotEmpty) {
      return response;
    } else {
      throw FormatException('AI service returned no information for barcode.');
    }
  }

  @override
  Future<AiVegetarianCheckResponse> checkVegetarianWithAi({
    required String ingredients,
    required String barcode,
    required Language language,
  }) async {
    String translated = ingredients;
    for (final MapEntry<String, String> entry
        in _remoteEmojiToWordMap.entries) {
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

    final String sanitizedIngredients;
    if (letterOrDigitRegex.hasMatch(cleanedIngredients)) {
      sanitizedIngredients = cleanedIngredients;
    } else if (cleanedIngredients.isNotEmpty) {
      sanitizedIngredients = cleanedIngredients;
    } else {
      sanitizedIngredients = ingredients;
    }

    return _restClient.checkVegetarianWithAi(
      AiVegetarianCheckRequest(
        ingredients: sanitizedIngredients,
        barcode: barcode,
        language: language.isoLanguageCode,
      ),
    );
  }

  @override
  Future<void> addVegetarianLabel({required String barcode}) async {
    final User user =
        OpenFoodAPIConfiguration.globalUser ??
        const User(
          userId: Env.openFoodUserId,
          password: Env.openFoodPassword,
          comment: constants.openFoodUserComment,
        );

    // 1. Fetch existing product to preserve its data and ingredients
    Product? existingProduct;
    try {
      final ProductResultV3 result = await OpenFoodAPIClient.getProductV3(
        ProductQueryConfiguration(
          barcode,
          language: OpenFoodFactsLanguage.ENGLISH,
          fields: <ProductField>[ProductField.ALL],
          version: ProductQueryVersion.latestVersion,
        ),
      );
      if (result.hasSuccessfulStatus) {
        existingProduct = result.product;
      }
    } catch (e) {
      debugPrint('Failed to fetch product before adding vegetarian label: $e');
    }

    final List<String> updatedLabelsTags = <String>[
      ...?existingProduct?.labelsTags,
    ];
    if (!updatedLabelsTags.contains('en:vegetarian')) {
      // The en prefix is part of the canonical taxonomy ID, independent of
      // the display language selected in the app.
      updatedLabelsTags.add('en:vegetarian');
    }

    final List<Ingredient>? updatedIngredients = existingProduct?.ingredients
        ?.map((Ingredient ing) {
          return Ingredient(
            rank: ing.rank,
            id: ing.id,
            text: ing.text,
            isInTaxonomy: ing.isInTaxonomy,
            percent: ing.percent,
            percentEstimate: ing.percentEstimate,
            vegan: ing.vegan,
            vegetarian: IngredientSpecialPropertyStatus.POSITIVE,
            fromPalmOil: ing.fromPalmOil,
            ingredients: ing.ingredients,
            bold: ing.bold,
          );
        })
        .toList();

    final Product editedProduct = Product(
      barcode: barcode,
      productName: existingProduct?.productName,
      brands: existingProduct?.brands,
      brandsTags: existingProduct?.brandsTags,
      ingredientsText: existingProduct?.ingredientsText,
      ingredients: updatedIngredients,
      labels: 'Vegetarian',
      labelsTags: updatedLabelsTags,
    );

    Status result = await OpenFoodAPIClient.saveProduct(user, editedProduct);

    if (result.status != 1) {
      // Try backup user if primary user fails
      final User backupUser = const User(
        userId: Env.openFoodBackupUserId,
        password: Env.openFoodPassword,
        comment: constants.openFoodUserComment,
      );
      result = await OpenFoodAPIClient.saveProduct(backupUser, editedProduct);
      debugPrint(
        'OFF backup saveProduct response: status=${result.status}, '
        'statusVerbose=${result.statusVerbose}, error=${result.error}, '
        'body=${result.body}',
      );
      if (result.status != 1) {
        throw Exception(
          'Could not save vegetarian label: '
          '${result.error ?? result.statusVerbose ?? 'Unknown error'}',
        );
      }
    }
  }

  @override
  Future<void> addNonVegetarianLabel({required String barcode}) async {
    final User user =
        OpenFoodAPIConfiguration.globalUser ??
        const User(
          userId: Env.openFoodUserId,
          password: Env.openFoodPassword,
          comment: constants.openFoodUserComment,
        );

    // 1. Fetch existing product to preserve its data and ingredients
    Product? existingProduct;
    try {
      final ProductResultV3 result = await OpenFoodAPIClient.getProductV3(
        ProductQueryConfiguration(
          barcode,
          language: OpenFoodFactsLanguage.ENGLISH,
          fields: <ProductField>[ProductField.ALL],
          version: ProductQueryVersion.latestVersion,
        ),
      );
      if (result.hasSuccessfulStatus) {
        existingProduct = result.product;
      }
    } catch (e) {
      debugPrint(
        'Failed to fetch product before adding non-vegetarian label: $e',
      );
    }

    final List<String> updatedLabelsTags = <String>[
      ...?existingProduct?.labelsTags,
    ];
    if (!updatedLabelsTags.contains('en:non-vegetarian')) {
      updatedLabelsTags.add('en:non-vegetarian');
    }
    // Remove conflicting vegetarian label if present
    updatedLabelsTags.remove('en:vegetarian');

    final List<Ingredient>? updatedIngredients = existingProduct?.ingredients
        ?.map((Ingredient ing) {
          return Ingredient(
            rank: ing.rank,
            id: ing.id,
            text: ing.text,
            isInTaxonomy: ing.isInTaxonomy,
            percent: ing.percent,
            percentEstimate: ing.percentEstimate,
            vegan: ing.vegan,
            vegetarian: IngredientSpecialPropertyStatus.NEGATIVE,
            fromPalmOil: ing.fromPalmOil,
            ingredients: ing.ingredients,
            bold: ing.bold,
          );
        })
        .toList();

    final Product editedProduct = Product(
      barcode: barcode,
      productName: existingProduct?.productName,
      brands: existingProduct?.brands,
      brandsTags: existingProduct?.brandsTags,
      ingredientsText: existingProduct?.ingredientsText,
      ingredients: updatedIngredients,
      labels: 'Non-Vegetarian',
      labelsTags: updatedLabelsTags,
    );

    Status result = await OpenFoodAPIClient.saveProduct(user, editedProduct);

    if (result.status != 1) {
      // Try backup user if primary user fails
      final User backupUser = const User(
        userId: Env.openFoodBackupUserId,
        password: Env.openFoodPassword,
        comment: constants.openFoodUserComment,
      );
      result = await OpenFoodAPIClient.saveProduct(backupUser, editedProduct);
      debugPrint(
        'OFF backup saveProduct response: status=${result.status}, '
        'statusVerbose=${result.statusVerbose}, error=${result.error}, '
        'body=${result.body}',
      );
      if (result.status != 1) {
        throw Exception(
          'Could not save non-vegetarian label: '
          '${result.error ?? result.statusVerbose ?? 'Unknown error'}',
        );
      }
    }
  }

  @override
  Future<void> saveNonFoodProduct({required String barcode}) async {
    final Map<String, Object?> productParameters = <String, Object?>{
      'product_type': 'product',
      'ingredients_text': '',
      for (final OpenFoodFactsLanguage offLang in OpenFoodFactsLanguage.values)
        'ingredients_text_${offLang.code}': '',
      'ingredients': <Object?>[],
      'categories_tags': <String>[constants.nonFoodCategoryTag],
      'labels_tags': <String>[constants.nonFoodCategoryTag],
    };

    final User openFoodUser =
        OpenFoodAPIConfiguration.globalUser ??
        const User(
          userId: Env.openFoodUserId,
          password: Env.openFoodPassword,
          comment: constants.openFoodUserComment,
        );

    final User backupUser = const User(
      userId: Env.openFoodBackupUserId,
      password: Env.openFoodPassword,
      comment: constants.openFoodUserComment,
    );

    try {
      await OpenFoodAPIClient.patchProductV3(
        barcode: barcode,
        productParameters: productParameters,
        user: openFoodUser,
        uriHelper: const UriProductHelper(
          domain: constants.openFoodFactsDomain,
        ),
      );
    } catch (e) {
      debugPrint('OFF patch on openfoodfacts.org skipped/failed: $e');
    }

    try {
      debugPrint(
        'OFF saveNonFoodProduct sending patch for barcode: $barcode...',
      );
      final ProductResultV3 result = await OpenFoodAPIClient.patchProductV3(
        barcode: barcode,
        productParameters: productParameters,
        user: openFoodUser,
        uriHelper: const UriProductHelper(
          domain: constants.openProductsFactsDomain,
        ),
      );
      debugPrint(
        'OPF saveNonFoodProduct primary response: status=${result.status}, '
        'hasSuccessfulStatus=${result.hasSuccessfulStatus}, '
        'result=${result.result}',
      );
      if (!result.hasSuccessfulStatus) {
        throw Exception(
          'Could not save non-food status: status=${result.status}',
        );
      }
    } catch (error) {
      debugPrint(
        'OPF saveNonFoodProduct primary failed: $error, trying backup user',
      );
      final ProductResultV3 result = await OpenFoodAPIClient.patchProductV3(
        barcode: barcode,
        productParameters: productParameters,
        user: backupUser,
        uriHelper: const UriProductHelper(
          domain: constants.openProductsFactsDomain,
        ),
      );
      debugPrint(
        'OPF saveNonFoodProduct backup response: status=${result.status}, '
        'hasSuccessfulStatus=${result.hasSuccessfulStatus}, '
        'result=${result.result}',
      );
      if (!result.hasSuccessfulStatus) {
        throw Exception(
          'Could not save non-food status with backup user: $error',
        );
      }
    }
  }

  @override
  Future<void> updateProductDetails({
    required String barcode,
    required String productName,
    required bool canHaveIngredients,
  }) async {
    final Map<String, Object?> productParameters = <String, Object?>{
      'product_name': productName,
      for (final OpenFoodFactsLanguage offLang in OpenFoodFactsLanguage.values)
        'product_name_${offLang.code}': productName,
      'product_type': canHaveIngredients ? 'food' : 'product',
      if (!canHaveIngredients) ...<String, Object?>{
        'ingredients_text': '',
        for (final OpenFoodFactsLanguage offLang
            in OpenFoodFactsLanguage.values)
          'ingredients_text_${offLang.code}': '',
        'ingredients': <Object?>[],
        'categories_tags': <String>[constants.nonFoodCategoryTag],
      },
    };

    final UriProductHelper uriHelper = canHaveIngredients
        ? const UriProductHelper(domain: constants.openFoodFactsDomain)
        : const UriProductHelper(domain: constants.openProductsFactsDomain);

    final User openFoodUser =
        OpenFoodAPIConfiguration.globalUser ??
        const User(
          userId: Env.openFoodUserId,
          password: Env.openFoodPassword,
          comment: constants.openFoodUserComment,
        );

    final User backupUser = const User(
      userId: Env.openFoodBackupUserId,
      password: Env.openFoodPassword,
      comment: constants.openFoodUserComment,
    );

    if (!canHaveIngredients) {
      try {
        await OpenFoodAPIClient.patchProductV3(
          barcode: barcode,
          productParameters: productParameters,
          user: openFoodUser,
          uriHelper: const UriProductHelper(
            domain: constants.openFoodFactsDomain,
          ),
        );
      } catch (e) {
        debugPrint('OFF patch on openfoodfacts.org skipped/failed: $e');
      }
    }

    try {
      final ProductResultV3 result = await OpenFoodAPIClient.patchProductV3(
        barcode: barcode,
        productParameters: productParameters,
        user: openFoodUser,
        uriHelper: uriHelper,
      );

      if (!result.hasSuccessfulStatus) {
        throw Exception(
          'Could not update product details: status=${result.status}',
        );
      }
    } catch (error) {
      debugPrint(
        'OFF updateProductDetails primary failed: $error, trying backup user',
      );
      final ProductResultV3 result = await OpenFoodAPIClient.patchProductV3(
        barcode: barcode,
        productParameters: productParameters,
        user: backupUser,
        uriHelper: uriHelper,
      );

      if (!result.hasSuccessfulStatus) {
        throw Exception(
          'Could not update product details with backup user: $error',
        );
      }
    }
  }

  @override
  Future<void> addProduct(ProductInfo product) async {
    final String ingredientsText = product.ingredientList.join(',');
    final Product newProduct = Product(
      barcode: product.barcode,
      productName: product.name,
      genericName: product.name,
      brands: product.brand,
      brandsTags: <String>[product.brand],
      countries: product.countrySold,
      countriesTags: product.countryTags,
      quantity: product.quantity,
      ingredients: product.ingredientList
          .mapIndexed(
            (int rank, String ingredient) => Ingredient(
              rank: rank,
              text: ingredient,
              vegan: product.isVegan
                  ? IngredientSpecialPropertyStatus.POSITIVE
                  : IngredientSpecialPropertyStatus.IGNORE,
              vegetarian: product.isVegetarian
                  ? IngredientSpecialPropertyStatus.POSITIVE
                  : IngredientSpecialPropertyStatus.IGNORE,
            ),
          )
          .toList(),
      ingredientsText: ingredientsText,
      categories: product.countryTags.join(','),
      categoriesTags: product.categoryTags,
      packaging: product.packaging,
      packagingTags: <String>[product.packaging],
    );

    final User openFoodUser =
        OpenFoodAPIConfiguration.globalUser ??
        const User(
          userId: Env.openFoodUserId,
          password: Env.openFoodPassword,
          comment: constants.openFoodUserComment,
        );
    try {
      await _saveProductToOpenFoodFacts(
        newProduct: newProduct,
        openFoodUser: openFoodUser,
      );
    } catch (error) {
      if (error is BadRequestError) {
        await _saveProductToOpenFoodFacts(
          newProduct: newProduct,
          openFoodUser: const User(
            userId: Env.openFoodBackupUserId,
            password: Env.openFoodPassword,
            comment: constants.openFoodUserComment,
          ),
        );
      }
    }
  }

  Future<void> _saveProductToOpenFoodFacts({
    required Product newProduct,
    required User openFoodUser,
  }) async {
    final Status result = await OpenFoodAPIClient.saveProduct(
      openFoodUser,
      newProduct,
    );

    if (result.status == HttpStatus.badRequest) {
      String formattedProductDetails =
          'Product details not available or too '
          'large to print directly.';
      try {
        // Attempt to serialize the product to JSON for better readability if
        // it's complex.
        formattedProductDetails = jsonEncode(newProduct.toJson());
      } catch (e) {
        formattedProductDetails =
            'Could not serialize product to JSON: $e. '
            'Basic details: Barcode: ${newProduct.barcode}, '
            'Name: ${newProduct.productName}';
      }

      final String debugMessage =
          """
      ===============================================================
      ERROR: Failed to save product to OpenFoodFacts (BadRequest)
      ---------------------------------------------------------------
      User ID: ${openFoodUser.userId}
      ---------------------------------------------------------------
      Product Sent (summary or full JSON if possible):
      $formattedProductDetails 
      ---------------------------------------------------------------
      API Response Status Code: ${result.status}
      API Response Status Details: 
      ${result.statusVerbose ?? 'No verbose status'}
      API Response Error Message: 
      ${result.error ?? 'No specific error message from API.'}
      API Response Body:
      ${result.body ?? 'No response body.'}
      ===============================================================
      """;
      debugPrint(debugMessage);
      throw BadRequestError(
        result.body != null
            ? 'Failed to save product. Server response: ${result.body}'
            : 'Product could not be added.\n${result.error ?? ''}. '
                  'Status: ${result.status}',
      );
    } else if (result.status != 1) {
      throw Exception('product could not be added ${result.error ?? ''}');
    }
  }

  @override
  Future<void> addIngredients(ProductPhoto photo) {
    final SendImage image = SendImage(
      barcode: photo.info.barcode,
      imageUri: Uri.parse(photo.path),
      imageField: ImageField.INGREDIENTS,
    );
    final User openFoodUser =
        OpenFoodAPIConfiguration.globalUser ??
        const User(
          userId: Env.openFoodUserId,
          password: Env.openFoodPassword,
          comment: constants.openFoodUserComment,
        );

    return _uploadProductImageToOpenFoodFacts(
      image: image,
      openFoodUser: openFoodUser,
    );
  }

  @override
  Future<void> addOrigin({
    required String barcode,
    required String origin,
    required String photoPath,
  }) async {
    final User openFoodUser =
        OpenFoodAPIConfiguration.globalUser ??
        const User(
          userId: Env.openFoodUserId,
          password: Env.openFoodPassword,
          comment: constants.openFoodUserComment,
        );

    if (photoPath.isNotEmpty) {
      final SendImage image = SendImage(
        barcode: barcode,
        imageUri: Uri.parse(photoPath),
        imageField: ImageField.OTHER,
      );
      await _uploadProductImageToOpenFoodFacts(
        image: image,
        openFoodUser: openFoodUser,
      );
    }

    if (origin.isNotEmpty) {
      final Product editedProduct = Product()
        ..barcode = barcode
        ..origins = origin;

      final Status result = await OpenFoodAPIClient.saveProduct(
        openFoodUser,
        editedProduct,
      );

      if (result.status != 1) {
        final User backupUser = const User(
          userId: Env.openFoodBackupUserId,
          password: Env.openFoodPassword,
          comment: constants.openFoodUserComment,
        );
        final Status backupResult = await OpenFoodAPIClient.saveProduct(
          backupUser,
          editedProduct,
        );
        if (backupResult.status != 1) {
          throw Exception(
            'Could not save origin: ${result.error ?? backupResult.error}',
          );
        }
      }
    }
  }

  @override
  Future<String> extractIngredients(ProductPhoto productPhoto) async {
    final User user =
        OpenFoodAPIConfiguration.globalUser ??
        const User(
          userId: Env.openFoodUserId,
          password: Env.openFoodPassword,
          comment: constants.openFoodUserComment,
        );

    final OpenFoodFactsLanguage language =
        productPhoto.info.language.isUkrainian
        ? OpenFoodFactsLanguage.UKRAINIAN
        : OpenFoodFactsLanguage.ENGLISH;

    // Ensure the image is available on the server before attempting OCR.
    // If a new photo was taken locally, it must be uploaded first.
    if (productPhoto.path.isNotEmpty) {
      debugPrint('Uploading new image before OCR: ${productPhoto.path}');
      await addIngredients(productPhoto);
      // Give the server a moment to process the image.
      await Future<void>.delayed(const Duration(seconds: 2));
    } else if (productPhoto.info.imageIngredientsUrl.isEmpty) {
      throw Exception(
        'No ingredients image available to extract text from. '
        'Please take a photo first.',
      );
    }

    debugPrint(
      'OCR Request: Barcode=${productPhoto.info.barcode}, Language=$language',
    );
    OcrIngredientsResult ocrResponse =
        await OpenFoodAPIClient.extractIngredients(
          user,
          productPhoto.info.barcode,
          language,
        );

    debugPrint('OCR Response: Status=${ocrResponse.status}');

    // Status 1 often means the image for the requested language was not found.
    // This happens when the product has an ingredients image in a different
    // language than the one requested (e.g., product is Ukrainian but the
    // app is in English).
    if (ocrResponse.status == 1) {
      final OpenFoodFactsLanguage fallbackLanguage =
          language == OpenFoodFactsLanguage.UKRAINIAN
          ? OpenFoodFactsLanguage.ENGLISH
          : OpenFoodFactsLanguage.UKRAINIAN;

      debugPrint(
        'OCR failed with status 1 for $language. '
        'Trying fallback language: $fallbackLanguage',
      );

      ocrResponse = await OpenFoodAPIClient.extractIngredients(
        user,
        productPhoto.info.barcode,
        fallbackLanguage,
      );
      debugPrint('Fallback OCR Response: Status=${ocrResponse.status}');
    }

    debugPrint('OCR Response Text: ${ocrResponse.ingredientsTextFromImage}');

    if (ocrResponse.status != 0 && ocrResponse.status != 200) {
      debugPrint(
        'OCR extraction failed (status: ${ocrResponse.status}). '
        'Proceeding to editor with empty text to allow manual entry.',
      );
      return '';
    }

    return ocrResponse.ingredientsTextFromImage ?? '';
  }

  @override
  Future<void> saveIngredients({
    required String barcode,
    required String ingredientsText,
    required Language language,
  }) async {
    final User user =
        OpenFoodAPIConfiguration.globalUser ??
        const User(
          userId: Env.openFoodUserId,
          password: Env.openFoodPassword,
          comment: constants.openFoodUserComment,
        );

    final OpenFoodFactsLanguage offLanguage = language.isUkrainian
        ? OpenFoodFactsLanguage.UKRAINIAN
        : OpenFoodFactsLanguage.ENGLISH;

    final Product editedProduct = Product(
      barcode: barcode,
      ingredientsText: ingredientsText,
      ingredientsTextInLanguages: <OpenFoodFactsLanguage, String>{
        offLanguage: ingredientsText,
      },
    );

    final Status result = await OpenFoodAPIClient.saveProduct(
      user,
      editedProduct,
    );

    if (result.status != 1) {
      throw Exception('Could not save ingredients: ${result.error}');
    }
  }

  Future<void> _uploadProductImageToOpenFoodFacts({
    required SendImage image,
    required User openFoodUser,
  }) async {
    try {
      final Status status = await OpenFoodAPIClient.addProductImage(
        openFoodUser,
        image,
      );

      if (status.status == HttpStatus.internalServerError) {
        throw InternalServerError(
          'Image could not be uploaded: ${status.error}.\n'
          '${status.imageId != null ? status.imageId.toString() : ''}',
        );
      } else if (status.status == HttpStatus.forbidden &&
          openFoodUser.userId != Env.openFoodBackupUserId) {
        debugPrint(
          'WARN: Image upload forbidden for primary user '
          "'${openFoodUser.userId}' (barcode: ${image.barcode}). Attempting "
          "with backup user '${Env.openFoodBackupUserId}'.",
        );
        await _uploadProductImageToOpenFoodFacts(
          image: image,
          openFoodUser: const User(
            userId: Env.openFoodBackupUserId,
            password: Env.openFoodPassword,
            comment: constants.openFoodUserComment,
          ),
        );
      } else if (status.status == HttpStatus.forbidden) {
        // This means the upload was forbidden EVEN FOR THE BACKUP USER.
        // This is a critical failure for this operation. Log and throw a
        // specific error.
        const String errorMessage =
            'Image upload failed. Please try again later.';
        final String debugMessage =
            """
        ===============================================================
        CRITICAL ERROR: Image upload forbidden even for Backup User
        ---------------------------------------------------------------
        Attempted Backup User ID: 
        ${openFoodUser.userId} (which is Env.openFoodBackupUserId)
        Barcode: ${image.barcode}
        Image URI: ${image.imageUri}
        Image Field: ${image.imageField}
        ---------------------------------------------------------------
        API Response Status Code: ${status.status}
        API Response Status Details: 
        ${status.statusVerbose ?? 'No verbose status'}
        API Response Error Message: 
        ${status.error ?? 'No specific error message from API.'}
        API Response Body: ${status.body ?? 'No response body.'}
        ===============================================================
        """;
        debugPrint(debugMessage);
        throw BackupUserForbiddenException(
          message: errorMessage,
          barcode: image.barcode,
          attemptedUserId: openFoodUser.userId,
        );
      } else if (status.status != 'status ok') {
        // If the image was already sent, we can consider it a success for our
        // purposes (OCR can still be attempted).
        if (status.error?.toLowerCase().contains('already been sent') == true) {
          debugPrint(
            'Image already exists on server (status: ${status.status}, '
            'error: ${status.error}). Proceeding to OCR...',
          );
          return;
        }

        // This is a catch-all for unexpected non-OK statuses.
        final String errorMessage =
            'Image upload failed: ${status.error ?? 'Unknown error'}. '
            'Please try again.';

        final String debugMessage =
            """
        ===============================================================
        ERROR: Unexpected status during image upload
        ---------------------------------------------------------------
        User ID: ${openFoodUser.userId}
        Barcode: ${image.barcode}
        Image URI: ${image.imageUri}
        Image Field: ${image.imageField}
        ---------------------------------------------------------------
        API Response Status Code: ${status.status}
        API Response Status Details: 
        ${status.statusVerbose ?? 'No verbose status'}
        API Response Error Message: 
        ${status.error ?? 'No specific error message from API.'}
        API Response Body: ${status.body ?? 'No response body.'}
        API Response Image ID: ${status.imageId?.toString() ?? 'N/A'}
        ===============================================================
        """;
        debugPrint(debugMessage);

        throw Exception(errorMessage);
      }
    } on ClientException catch (e, s) {
      // Specifically catch ClientException.

      final String caughtExceptionType = e.runtimeType.toString();
      String additionalContext = '';

      // Check for Connection Refused specifically.
      if (e.message.toLowerCase().contains('connection refused')) {
        additionalContext =
            '\nPOSSIBLE CAUSE: Network issue, '
            'server (world.openfoodfacts.org) down/misconfigured, '
            'or incorrect API '
            'endpoint/port being used by the HTTP client. '
            'Ensure the endpoint is correct and accessible '
            '(usually HTTPS port 443).';

        if (e.uri != null) {
          additionalContext += '\nAttempted URI: ${e.uri}';

          if ('${e.uri}' ==
              'https://world.openfoodfacts.org/cgi/product_image_upload.pl') {
            final String detailedMessage =
                'Could not connect to the Open Food Facts image upload server. '
                'Please check your internet connection or try again later. '
                '(Details: Connection refused to ${e.uri})';

            final String debugLog =
                '''
          ===============================================================
          CRITICAL ERROR (ApiConnectionRefusedException Thrown)
          ---------------------------------------------------------------
          Exception Type: 
          ApiConnectionRefusedException (wrapping $caughtExceptionType)
          Exception Message: $detailedMessage
          Original Exception: $e
          $additionalContext
          ---------------------------------------------------------------
          User ID: ${openFoodUser.userId}
          Barcode: ${image.barcode}
          Image URI: ${image.imageUri}
          Image Field: ${image.imageField}
          ---------------------------------------------------------------
          Stack Trace for original ClientException:
          $s
          ===============================================================
          ''';
            debugPrint(debugLog);

            // Throw custom, more specific exception.
            throw ApiConnectionRefusedException(
              message: detailedMessage,
              attemptedUri: e.uri,
              // Store the original raw message.
              originalExceptionMessage: e.message,
            );
          }
        }
      }
      // Fallback logging for other ClientExceptions or if the specific URI
      // condition wasn't met.
      final String debugMessage =
          '''
    ===============================================================
    CLIENT EXCEPTION during _uploadProductImageToOpenFoodFacts
    ---------------------------------------------------------------
    Exception Type: $caughtExceptionType
    Exception Message: $e
    $additionalContext
    ---------------------------------------------------------------
    User ID: ${openFoodUser.userId}
    Barcode: ${image.barcode}
    Image URI: ${image.imageUri}
    Image Field: ${image.imageField}
    ---------------------------------------------------------------
    Stack Trace: $s
    ===============================================================
    ''';
      debugPrint(debugMessage);
      // Rethrow the original ClientException if not handled by custom
      // exception.
      rethrow;
    } catch (e, s) {
      // Catch ANY exception from OpenFoodAPIClient.addProductImage or
      // subsequent logic.

      final String caughtExceptionType = e.runtimeType.toString();
      final String additionalContext = '';

      final String debugMessage =
          '''
      ===============================================================
      CRITICAL ERROR during _uploadProductImageToOpenFoodFacts
      ---------------------------------------------------------------
      Exception Type: $caughtExceptionType
      Exception Message: $e
      $additionalContext
      ---------------------------------------------------------------
      User ID: ${openFoodUser.userId}
      Barcode: ${image.barcode}
      Image URI: ${image.imageUri}
      Image Field: ${image.imageField}
      ---------------------------------------------------------------
      Stack Trace: $s
      ===============================================================
      ''';

      debugPrint(debugMessage);
      // Rethrow the error to be handled by the calling method
      // (_onAddIngredientsPhoto).
      rethrow;
    }
  }

  /// Extract the ingredients of an existing product of the OpenFoodFacts
  /// database that has already ingredient image otherwise it should be added
  /// first to the server and then this can be called.
  @override
  Future<String> getIngredientsText(LocalizedCode barcode) =>
      OpenFoodAPIClient.extractIngredients(
        OpenFoodAPIConfiguration.globalUser ??
            const User(
              userId: Env.openFoodUserId,
              password: Env.openFoodPassword,
              comment: constants.openFoodUserComment,
            ),
        barcode.code,
        barcode.language.isEnglish
            ? OpenFoodFactsLanguage.ENGLISH
            : OpenFoodFactsLanguage.UKRAINIAN,
      ).then(
        (OcrIngredientsResult response) =>
            response.status != 0 ? '' : response.ingredientsTextFromImage ?? '',
      );

  bool _isWebsite(String input) {
    final RegExp regex = RegExp(
      r'^(http:\/\/www\.|https:\/\/www\.|http:\/\/|https:\/\/)?[a-z0-9]+([\-\.]'
      r'{1}[a-z0-9]+)*\.[a-z]{2,5}(:[0-9]{1,5})?(\/.*)?$',
    );
    return regex.hasMatch(input);
  }

  /// Checks if the provided [barcode] is a valid Amazon ASIN.
  ///
  /// Amazon ASINs typically follow the pattern: A followed by 10 characters,
  /// which are typically alphanumeric.
  ///
  /// Returns `true` if [barcode] is a valid Amazon ASIN, and `false` otherwise.
  bool _isAmazonAsin(String barcode) {
    final RegExp asinPattern = RegExp(r'^[A-Z0-9]{10}$');
    return asinPattern.hasMatch(barcode);
  }

  bool _isBarcode(String input) {
    // Typical barcodes are between 8 and 14 digits long.
    if (input.length < 8 || input.length > 14) {
      return false;
    }
    // Check if the string contains only digits
    for (int i = 0; i < input.length; i++) {
      if (input.codeUnitAt(i) < '0'.codeUnitAt(0) ||
          input.codeUnitAt(i) > '9'.codeUnitAt(0)) {
        return false;
      }
    }
    return true;
  }

  /// Extract the ingredients of an existing product of the OpenFoodFacts
  /// database that does not have ingredient image and then save it back to the
  /// OFF server.
  // ignore: unused_element
  Future<void> _saveAndExtractIngredient(ProductPhoto photo) async {
    // A registered user login for https://world.openfoodfacts.org/ is required.
    final User user =
        OpenFoodAPIConfiguration.globalUser ??
        const User(
          userId: Env.openFoodUserId,
          password: Env.openFoodPassword,
          comment: constants.openFoodUserComment,
        );

    final OpenFoodFactsLanguage language = photo.info.language.isUkrainian
        ? OpenFoodFactsLanguage.UKRAINIAN
        : OpenFoodFactsLanguage.ENGLISH;

    final SendImage image = SendImage(
      barcode: photo.info.barcode,
      imageUri: Uri.parse(photo.path),
      imageField: ImageField.INGREDIENTS,
    );

    //Add the ingredients image to the server
    Status results = await OpenFoodAPIClient.addProductImage(user, image);

    if (results.status == null) {
      throw Exception('Adding image failed');
    }

    final OcrIngredientsResult ocrResponse =
        await OpenFoodAPIClient.extractIngredients(
          user,
          photo.info.barcode,
          language,
        );

    if (ocrResponse.status != 0) {
      throw Exception("Text can't be extracted.");
    }

    final ProductInfo product = photo.info;
    final String ingredientsText =
        ocrResponse.ingredientsTextFromImage ??
        photo.info.ingredientList.join(',');
    final Product editedProduct = Product(
      barcode: product.barcode,
      productName: product.name,
      productNameInLanguages: <OpenFoodFactsLanguage, String>{
        language: product.name,
      },
      genericName: product.name,
      brands: product.brand,
      brandsTags: <String>[product.brand],
      countries: product.countrySold,
      countriesTags: product.countryTags,
      countriesTagsInLanguages: <OpenFoodFactsLanguage, List<String>>{
        language: product.countryTags,
      },
      lang: language,
      quantity: product.quantity,
      ingredients: product.ingredientList
          .mapIndexed(
            (int rank, String ingredient) => Ingredient(
              rank: rank,
              text: ingredient,
              vegan: product.isVegan
                  ? IngredientSpecialPropertyStatus.POSITIVE
                  : IngredientSpecialPropertyStatus.IGNORE,
              vegetarian: product.isVegetarian
                  ? IngredientSpecialPropertyStatus.POSITIVE
                  : IngredientSpecialPropertyStatus.IGNORE,
            ),
          )
          .toList(),
      ingredientsText: ingredientsText,
      ingredientsTextInLanguages: <OpenFoodFactsLanguage, String>{
        language: ingredientsText,
      },
      categories: product.countryTags.join(','),
      categoriesTags: product.categoryTags,
      categoriesTagsInLanguages: <OpenFoodFactsLanguage, List<String>>{
        language: product.categoryTags,
      },
      packaging: product.packaging,
      packagingTags: <String>[product.packaging],
    );

    // Save the extracted ingredients to the product on the OFF server
    results = await OpenFoodAPIClient.saveProduct(user, editedProduct);

    if (results.status != 1) {
      throw Exception('product could not be added');
    }

    //Get The saved product's ingredients from the server
    final ProductQueryConfiguration configurations = ProductQueryConfiguration(
      photo.info.barcode,
      language: language,
      fields: <ProductField>[ProductField.INGREDIENTS_TEXT],
      version: ProductQueryVersion.latestVersion,
    );
    final ProductResultV3 productResult = await OpenFoodAPIClient.getProductV3(
      configurations,
      user: user,
    );

    if (productResult.status != ProductResultV3.statusSuccess) {
      throw Exception(
        'product not found, please insert data for ${photo.info.barcode}',
      );
    }
  }
}

const Map<String, String> _remoteEmojiToWordMap = <String, String>{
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
