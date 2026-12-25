import 'package:entities/entities.dart';
import 'package:flutter_translate/flutter_translate.dart';
import 'package:interface_adapters/src/ui/res/color/material_colors.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Modal bottom sheet displaying native KSE Institute company details (stats,
/// reason, local business activity, about).
class KseCompanyDetailsBottomSheet extends StatelessWidget {
  const KseCompanyDetailsBottomSheet({
    required this.item,
    required this.language,
    super.key,
  });

  final KseItem item;
  final Language language;

  static Future<void> show(
    BuildContext context, {
    required KseItem item,
    required Language language,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext _) {
        return KseCompanyDetailsBottomSheet(item: item, language: language);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String countryText = item.country?.getTextForLanguage(language) ?? '';
    final String detailedStatusText =
        item.detailedStatus?.getTextForLanguage(language) ?? '';
    final String reasonText =
        item.reason?.value.getTextForLanguage(language) ?? '';
    final String localbusText =
        item.localbus?.getTextForLanguage(language) ?? '';
    final String aboutText = item.about?.getTextForLanguage(language) ?? '';

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        child: DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (BuildContext context, ScrollController scrollController) {
            return ListView(
              controller: scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: <Widget>[
                // Drag handle
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),

                // Company Title & Header Info
                Text(
                  item.displayName,
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: MaterialColors.primarySwatch,
                  ),
                ),
                if (countryText.isNotEmpty ||
                    detailedStatusText.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: <Widget>[
                      if (countryText.isNotEmpty)
                        Chip(
                          avatar: const Icon(
                            Icons.location_on_outlined,
                            size: 16,
                          ),
                          label: Text(countryText),
                          visualDensity: VisualDensity.compact,
                        ),
                      if (detailedStatusText.isNotEmpty)
                        Chip(
                          backgroundColor: Colors.red[50],
                          labelStyle: TextStyle(color: Colors.red[900]),
                          avatar: Icon(
                            Icons.warning_amber_rounded,
                            size: 16,
                            color: Colors.red[900],
                          ),
                          label: Text(detailedStatusText),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                ],
                const Divider(height: 24),

                // Stats Section
                if (item.stats.isNotEmpty) ...<Widget>[
                  Text(
                    translate('product_info.kse_details.stats_title'),
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: MaterialColors.primarySwatch,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: item.stats.map((KseStat stat) {
                      return _KseStatCard(stat: stat, language: language);
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                ],

                // Reason Section
                if (reasonText.isNotEmpty) ...<Widget>[
                  _KseDetailSection(
                    title: translate('product_info.kse_details.reason_title'),
                    icon: Icons.gavel,
                    content: reasonText,
                    textTheme: textTheme,
                  ),
                  const SizedBox(height: 16),
                ],

                // Local Business Activity Section
                if (localbusText.isNotEmpty) ...<Widget>[
                  _KseDetailSection(
                    title: translate('product_info.kse_details.localbus_title'),
                    icon: Icons.storefront,
                    content: localbusText,
                    textTheme: textTheme,
                  ),
                  const SizedBox(height: 16),
                ],

                // About Company Section
                if (aboutText.isNotEmpty) ...<Widget>[
                  _KseDetailSection(
                    title: translate('product_info.kse_details.about_title'),
                    icon: Icons.info_outline,
                    content: aboutText,
                    textTheme: textTheme,
                  ),
                  const SizedBox(height: 16),
                ],

                const SizedBox(height: 8),

                // External Source Button (B4Ukraine)
                FilledButton.icon(
                  onPressed: () => _openB4UkraineSource(context),
                  icon: const Icon(Icons.open_in_browser, size: 20),
                  label: Text(
                    translate('product_info.kse_details.open_source'),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            );
          },
        ),
      ),
    );
  }

  void _openB4UkraineSource(BuildContext context) {
    final String rawUrl = item.companyPage?.getUrlForLanguage(language) ?? '';
    final String url = KseCompanyPage.convertToB4UkraineUrl(rawUrl);
    final Uri uri = Uri.parse(url);
    launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

class _KseDetailSection extends StatelessWidget {
  const _KseDetailSection({
    required this.title,
    required this.icon,
    required this.content,
    required this.textTheme,
  });

  final String title;
  final IconData icon;
  final String content;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.grey[100],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, size: 20, color: MaterialColors.primarySwatch),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: MaterialColors.primarySwatch,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(content, style: textTheme.bodyMedium?.copyWith(height: 1.4)),
          ],
        ),
      ),
    );
  }
}

class _KseStatCard extends StatelessWidget {
  const _KseStatCard({required this.stat, required this.language});

  final KseStat stat;
  final Language language;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String valStr = stat.val.getTextForLanguage(language);
    final String nameStr = stat.name.getTextForLanguage(language);

    return Container(
      width: 105,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.blueGrey[50],
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            valStr,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: MaterialColors.primarySwatch,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            nameStr,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: Colors.grey[700],
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
