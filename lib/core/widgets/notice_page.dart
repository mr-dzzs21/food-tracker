import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../app_info.dart';
import '../links.dart';

/// Render the same source text as the local pages, even in airplane mode.
/// Only explicit taps on external references open a browser/mail client.
Future<void> showNotice(BuildContext context, {bool legal = false}) {
  final l10n = AppLocalizations.of(context);
  final name = legal
      ? 'impressum'
      : (l10n.localeName == 'de' ? 'datenschutz' : 'privacy');
  return Navigator.of(
    context,
    rootNavigator: true,
  ).push<void>(MaterialPageRoute(builder: (_) => NoticePage(name: name)));
}

class NoticePage extends StatefulWidget {
  const NoticePage({super.key, required this.name});
  final String name;

  @override
  State<NoticePage> createState() => _NoticePageState();
}

class _NoticePageState extends State<NoticePage> {
  late final data = rootBundle
      .loadString('assets/data/notices.json')
      .then(
        (source) =>
            (jsonDecode(source) as Map<String, dynamic>)[widget.name]
                as Map<String, dynamic>,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final legal = widget.name == 'impressum';
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(legal ? l10n.aboutLegalNotice : l10n.aboutPrivacyPolicy),
      ),
      body: SafeArea(
        child: FutureBuilder(
          future: data,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(child: Text(l10n.errorGeneric));
            }
            final notice = snapshot.data;
            if (notice == null) {
              return const Center(child: CircularProgressIndicator());
            }
            final sections = (notice['sections'] as List)
                .cast<Map<String, dynamic>>();
            List<Widget> contents(Map<String, dynamic> section) => [
              for (final line in (section['text'] as List).cast<String>())
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SelectableText(line),
                ),
              for (final uri in (section['links'] as List).cast<String>().map(
                Uri.parse,
              ))
                TextButton.icon(
                  onPressed: () => openLink(context, uri),
                  icon: Icon(
                    uri.scheme == 'mailto'
                        ? Icons.email_outlined
                        : Icons.open_in_new,
                  ),
                  label: Text(uri.scheme == 'mailto' ? uri.path : uri.host),
                ),
            ];
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
              children: [
                if (notice['draft'] == true)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        l10n.localDraft,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                  )
                else
                  TextButton.icon(
                    icon: const Icon(Icons.open_in_new),
                    onPressed: () => openLink(
                      context,
                      legal
                          ? legalNoticeUri
                          : privacyPolicyUri(l10n.localeName),
                    ),
                    label: Text(l10n.legalExternal),
                  ),
                const SizedBox(height: 14),
                ...contents(sections.first),
                for (final section in sections.skip(1))
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(section['title'] as String),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: contents(section),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
