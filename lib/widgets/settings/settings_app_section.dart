import 'package:flutter/material.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/section_title.dart';

class SettingsAppSection extends StatelessWidget {
  const SettingsAppSection({super.key, required this.onPrivacy});

  final VoidCallback onPrivacy;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('App', style: SectionTitleStyle.compact),
        SizedBox(height: tokens.spacing.sm),
        const ListTile(
          leading: Icon(Icons.storage),
          title: Text('Storage'),
          subtitle: Text('Local SQLite database'),
        ),
        const ListTile(
          leading: Icon(Icons.info_outline),
          title: Text('Version'),
          subtitle: Text('0.1.0'),
        ),
        ListTile(
          key: const Key('settings-privacy-button'),
          leading: const Icon(Icons.privacy_tip_outlined),
          title: const Text('Privacy'),
          subtitle: const Text('What is stored and what you share'),
          trailing: const Icon(Icons.chevron_right),
          onTap: onPrivacy,
        ),
      ],
    );
  }
}
