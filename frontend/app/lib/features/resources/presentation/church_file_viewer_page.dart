import 'package:family_ui/family_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/church/church_models.dart';
import '../../../core/church/church_platform_view.dart';
import '../../../core/theme/app_theme.dart';

String churchPdfViewerSrc(String pdfUrl) {
  return '/church_pdf_viewer.html?url=${Uri.encodeQueryComponent(pdfUrl)}';
}

String churchReaderSrc(String pageUrl) {
  return '/api/church/read?url=${Uri.encodeQueryComponent(pageUrl)}';
}

class ChurchFileViewerPage extends StatelessWidget {
  const ChurchFileViewerPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.embedSrc,
    required this.fallbackUrl,
    this.isPdf = false,
  });

  factory ChurchFileViewerPage.forFile(ChurchFileItem file) {
    return ChurchFileViewerPage(
      title: file.title,
      subtitle: file.isPdf
          ? 'Arquivo oficial da Igreja • PDF'
          : 'Conteúdo oficial da Igreja',
      embedSrc:
          file.isPdf ? churchPdfViewerSrc(file.url) : churchReaderSrc(file.url),
      fallbackUrl: file.url,
      isPdf: file.isPdf,
    );
  }

  factory ChurchFileViewerPage.forPdf({
    required String title,
    required String pdfUrl,
    String subtitle = 'Partitura em PDF',
  }) {
    return ChurchFileViewerPage(
      title: title,
      subtitle: subtitle,
      embedSrc: churchPdfViewerSrc(pdfUrl),
      fallbackUrl: pdfUrl,
      isPdf: true,
    );
  }

  final String title;
  final String subtitle;
  final String embedSrc;
  final String fallbackUrl;
  final bool isPdf;

  Future<void> _openFallback() async {
    try {
      await launchUrl(Uri.parse(fallbackUrl),
          mode: LaunchMode.externalApplication);
    } catch (_) {
      //
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Scaffold(
      backgroundColor: palette.bgStart,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
              decoration: BoxDecoration(
                color: palette.card,
                border: Border(
                  bottom: BorderSide(
                    color: palette.border.withValues(alpha: .5),
                  ),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    tooltip: 'Voltar',
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.foreground,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (isPdf)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: palette.primary.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'PDF',
                        style: TextStyle(
                          color: palette.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xfff6efe8),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: palette.border.withValues(alpha: .6),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: palette.primary.withValues(alpha: .10),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: kIsWeb
                      ? buildChurchPlatformEmbed(src: embedSrc, title: title)
                      : Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.open_in_new_rounded,
                                  size: 42,
                                  color: palette.primary,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'A visualização integrada está disponível no navegador.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: palette.foreground,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                FamilyFilledButton.icon(
                                  onPressed: _openFallback,
                                  icon: const Icon(Icons.open_in_new_rounded),
                                  label: const Text('Abrir arquivo'),
                                ),
                              ],
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
