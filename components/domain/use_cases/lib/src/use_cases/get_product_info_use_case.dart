import 'package:entities/entities.dart';
import 'package:use_cases/use_cases.dart';

class GetProductInfoUseCase
    implements UseCase<Future<ProductInfo>, LocalizedCode> {
  const GetProductInfoUseCase(this._productInfoGateway);

  final ProductInfoGateway _productInfoGateway;

  @override
  Future<ProductInfo> call([
    LocalizedCode barcode = const LocalizedCode(code: ''),
  ]) async {
    final String code = barcode.code;
    final Language language = barcode.language;

    // Step 1: Barcode starts with 46 or 481: keep the existing Russian or
    // Belarusian product result. Do not call Leave Russia.
    if (code.startsWith(ProductInfo.russianBarcodePrefix) ||
        code.startsWith(ProductInfo.belarusianBarcodePrefix)) {
      return _getStandardProductInfo(barcode);
    } else {
      // If the code starts with 0, drop that first digit, then send the rest.
      final String searchCode = code.startsWith('0') ? code.substring(1) : code;

      // Step 2: Call the barcode endpoint, using the cache.
      KseResponse? leaveRussiaResponse;
      try {
        leaveRussiaResponse = await _productInfoGateway.getLeaveRussiaInfo(
          barcode: searchCode,
          language: language,
        );
      } catch (_) {
        leaveRussiaResponse = null;
      }

      final KseItem? kseCompanyRecord = leaveRussiaResponse?.firstItem;

      // Step 5: On timeout, error, or "Nothing was found": run current Open
      // Food Facts plus Yale-list path unchanged.
      if (kseCompanyRecord == null) {
        return _getStandardProductInfo(barcode);
      } else {
        final String companyUrl =
            kseCompanyRecord.companyPage?.getUrlForLanguage(language) ?? '';
        final String companyBrand = kseCompanyRecord.displayName;

        // Step 3: If status.key is stay:
        if (kseCompanyRecord.status?.isStay == true) {
          // Set the company as an active sponsor using the existing flag.
          // Use their name as the brand. Do not look that name up again in the
          // Yale JSON.
          final ProductInfo offProduct = await _fetchOffProductInfoSafely(
            barcode,
          );
          final String finalBrand = offProduct.brand.isNotEmpty
              ? offProduct.brand
              : companyBrand;

          return offProduct.copyWith(
            brand: finalBrand,
            isCompanyTerrorismSponsor: kseCompanyRecord.status?.isStay,
            leaveRussiaUrl: companyUrl,
            kseItem: kseCompanyRecord,
          );
        } else {
          // Step 4: If status.key is leave or exited:
          if (kseCompanyRecord.status?.isLeavingOrExited == true) {
            // Do not set the sponsor flag. Still keep their company-page URL.
            // Then run Open Food Facts as today, so vegetarian or vegan can
            // make the product green.
            final ProductInfo offProduct = await _fetchOffProductInfoSafely(
              barcode,
            );

            final String finalBrand = offProduct.brand.isNotEmpty
                ? offProduct.brand
                : companyBrand;

            return offProduct.copyWith(
              brand: finalBrand,
              isCompanyTerrorismSponsor: kseCompanyRecord.status?.isStay,
              leaveRussiaUrl: companyUrl,
              kseItem: kseCompanyRecord,
            );
          }
        }
      }
    }

    // Default fallback if statusKey is unknown
    return _getStandardProductInfo(barcode);
  }

  Future<ProductInfo> _fetchOffProductInfoSafely(LocalizedCode barcode) async {
    try {
      return await _productInfoGateway.getProductInfoAsFuture(barcode);
    } catch (_) {
      return ProductInfo(barcode: barcode.code, language: barcode.language);
    }
  }

  Future<ProductInfo> _getStandardProductInfo(LocalizedCode barcode) async {
    final ProductInfo product = await _productInfoGateway
        .getProductInfoAsFuture(barcode);
    if (product.brand.isNotEmpty || product.name.isNotEmpty) {
      try {
        final List<TerrorismSponsor> terrorismSponsors =
            await _productInfoGateway.getTerrorismSponsors();
        final bool isSponsor = terrorismSponsors.sponsoredBy(product);
        if (isSponsor) {
          final TerrorismSponsor? matchingSponsor = terrorismSponsors
              .findMatchingSponsor(product);
          if (matchingSponsor != null) {
            final KseItem fallbackKseItem = KseItem(
              name: matchingSponsor.name,
              companyName: matchingSponsor.name,
              status: KseStatus(
                key: matchingSponsor.status,
                en: matchingSponsor.status,
                uk: matchingSponsor.status,
              ),
              country: KseLocalizedText(
                en: matchingSponsor.country,
                uk: matchingSponsor.country,
              ),
              detailedStatus: KseLocalizedText(
                en: matchingSponsor.status,
                uk: matchingSponsor.status,
              ),
              about: KseLocalizedText(
                en: matchingSponsor.description,
                uk: matchingSponsor.description,
              ),
              localbus: KseLocalizedText(
                en: matchingSponsor.action,
                uk: matchingSponsor.action,
              ),
              companyPage: KseCompanyPage(
                en: matchingSponsor.websiteUrl,
                uk: matchingSponsor.websiteUrl,
              ),
            );

            return product.copyWith(
              isCompanyTerrorismSponsor: true,
              kseItem: fallbackKseItem,
              leaveRussiaUrl: matchingSponsor.websiteUrl,
            );
          }
          return product.copyWith(isCompanyTerrorismSponsor: true);
        }
        return product;
      } catch (_) {
        return product;
      }
    } else {
      return product;
    }
  }
}
