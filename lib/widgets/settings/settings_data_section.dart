import 'package:flutter/material.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/section_title.dart';

class SettingsDataSection extends StatelessWidget {
  const SettingsDataSection({
    super.key,
    required this.canExport,
    required this.exporting,
    required this.onExport,
    required this.onDeleteLocal,
    required this.onDeleteAccount,
    required this.showDeleteAccount,
  });

  final bool canExport;
  final bool exporting;
  final VoidCallback onExport;
  final VoidCallback onDeleteLocal;
  final VoidCallback onDeleteAccount;
  final bool showDeleteAccount;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;
    final error = Theme.of(context).colorScheme.error;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Data & privacy', style: SectionTitleStyle.compact),
        SizedBox(height: tokens.spacing.sm),
        if (canExport)
          ListTile(
            key: const Key('settings-export-button'),
            leading: exporting
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_outlined),
            title: const Text('Export my data'),
            subtitle: const Text('Download workouts, routines and records'),
            onTap: exporting ? null : onExport,
          ),
        ListTile(
          key: const Key('settings-delete-local-button'),
          leading: const Icon(Icons.delete_outline),
          title: const Text('Delete local data'),
          subtitle: const Text('Remove this account from this device'),
          onTap: onDeleteLocal,
        ),
        if (showDeleteAccount)
          ListTile(
            key: const Key('settings-delete-account-button'),
            leading: Icon(Icons.person_remove_outlined, color: error),
            title: Text('Delete account', style: TextStyle(color: error)),
            subtitle: const Text('Permanently delete cloud and local data'),
            onTap: onDeleteAccount,
          ),
      ],
    );
  }
}
