import 'package:flutter/material.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/section_title.dart';

class SettingsSocialSection extends StatelessWidget {
  const SettingsSocialSection({
    super.key,
    required this.onActivity,
    required this.onFriends,
  });

  final VoidCallback onActivity;
  final VoidCallback onFriends;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Social', style: SectionTitleStyle.compact),
        SizedBox(height: tokens.spacing.sm),
        ListTile(
          key: const Key('settings-activity-button'),
          leading: const Icon(Icons.dynamic_feed_outlined),
          title: const Text('Activity'),
          subtitle: const Text('Recent workouts and PRs from friends'),
          trailing: const Icon(Icons.chevron_right),
          onTap: onActivity,
        ),
        ListTile(
          key: const Key('settings-friends-button'),
          leading: const Icon(Icons.people_outline),
          title: const Text('Friends'),
          subtitle: const Text('Search, request and manage friends'),
          trailing: const Icon(Icons.chevron_right),
          onTap: onFriends,
        ),
      ],
    );
  }
}
