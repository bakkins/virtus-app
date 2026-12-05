import 'package:flutter/material.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';
import 'package:virtus_app/widgets/common/section_title.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return Scaffold(
      appBar: AppBar(title: const Text('Privacy')),
      body: ListView(
        key: const Key('privacy-screen'),
        padding: tokens.screenPadding,
        children: [
          const AppCard(
            child: Text(
              'Virtus is local-first. Your workouts are stored on your device '
              'and only leave it when you sign in and sync or choose to share '
              'content.',
            ),
          ),
          SizedBox(height: tokens.spacing.lg),
          const SectionTitle(
            'What is stored',
            style: SectionTitleStyle.compact,
          ),
          SizedBox(height: tokens.spacing.sm),
          const Text(
            'Your device keeps workouts, routines, exercise templates, '
            'personal records, weekly goals, bodyweight and profile details. '
            'Signed-in accounts also store this data in Supabase so it can be '
            'restored on another device.',
          ),
          SizedBox(height: tokens.spacing.lg),
          const SectionTitle(
            'What you share',
            style: SectionTitleStyle.compact,
          ),
          SizedBox(height: tokens.spacing.sm),
          const Text(
            'Workouts, personal records and routines are private by default. '
            'You choose Friends or Everyone per item. Exercise details can be '
            'hidden so friends see only the workout summary.',
          ),
          SizedBox(height: tokens.spacing.lg),
          const SectionTitle('Your controls', style: SectionTitleStyle.compact),
          SizedBox(height: tokens.spacing.sm),
          const Text(
            'You can turn off Discoverable, change sharing at any time, export '
            'a copy of your local data, delete local data, or delete your '
            'account and its cloud data from Settings.',
          ),
          SizedBox(height: tokens.spacing.lg),
          const SectionTitle('Security', style: SectionTitleStyle.compact),
          SizedBox(height: tokens.spacing.sm),
          const Text(
            'Online requests use Supabase authentication and row-level '
            'security. Other signed-in users can only read content you have '
            'shared with them. The app never embeds a service-role key.',
          ),
        ],
      ),
    );
  }
}
