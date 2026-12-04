import 'package:flutter/material.dart';
import 'package:virtus_app/repositories/auth_repository.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/account_section.dart';

class SignInScreen extends StatelessWidget {
  const SignInScreen({super.key, required this.repository, this.onSignedUp});

  final AuthRepository repository;
  final VoidCallback? onSignedUp;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return Scaffold(
      appBar: AppBar(title: const Text('Sign in')),
      body: ListView(
        key: const Key('sign-in-screen'),
        padding: tokens.screenPadding,
        children: [
          Text(
            'Sign in or create an account',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          SizedBox(height: tokens.spacing.sm),
          Text(
            'Sign in to sync your workouts, routines and profile across devices.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          SizedBox(height: tokens.spacing.lg),
          AccountSection(
            repository: repository,
            onSignedIn: () => Navigator.of(context).maybePop(),
            onSignedUp: onSignedUp,
          ),
        ],
      ),
    );
  }
}
