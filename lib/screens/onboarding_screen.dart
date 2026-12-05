import 'dart:async';

import 'package:flutter/material.dart';
import 'package:virtus_app/models/auth_user.dart';
import 'package:virtus_app/models/weekly_goals.dart';
import 'package:virtus_app/repositories/auth_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/screens/sign_in_screen.dart';
import 'package:virtus_app/theme/theme_extensions.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.settingsRepository,
    required this.authRepository,
    this.onSignedUp,
  });

  final SettingsRepository settingsRepository;
  final AuthRepository authRepository;
  final VoidCallback? onSignedUp;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pages = PageController();
  final TextEditingController _goal = TextEditingController(text: '3');
  final TextEditingController _bodyweight = TextEditingController();
  StreamSubscription<AuthUser?>? _authSubscription;
  int _index = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _authSubscription = widget.authRepository.authStateChanges().listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _pages.dispose();
    _goal.dispose();
    _bodyweight.dispose();
    super.dispose();
  }

  void _next() {
    _pages.nextPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  Future<void> _finish() async {
    if (_saving) return;
    setState(() => _saving = true);

    final parsedGoal = int.tryParse(_goal.text.trim()) ?? 3;
    final workouts = parsedGoal > 0 ? parsedGoal : 3;
    await widget.settingsRepository.saveGoals(WeeklyGoals(workouts: workouts));

    final weight = double.tryParse(_bodyweight.text.trim());
    if (weight != null && weight > 0) {
      await widget.settingsRepository.saveBodyweight(weight);
    }

    await widget.settingsRepository.completeOnboarding();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _openSignIn() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SignInScreen(
          repository: widget.authRepository,
          onSignedUp: widget.onSignedUp,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return Scaffold(
      key: const Key('onboarding-screen'),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pages,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (index) => setState(() => _index = index),
                children: [
                  _WelcomePage(onContinue: _next),
                  _SetupPage(
                    goal: _goal,
                    bodyweight: _bodyweight,
                    onContinue: _next,
                  ),
                  _AccountPage(
                    authRepository: widget.authRepository,
                    onSignIn: _openSignIn,
                    onFinish: _saving ? null : _finish,
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                tokens.spacing.lg,
                0,
                tokens.spacing.lg,
                tokens.spacing.lg,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 3; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _index ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _index
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage({required this.onContinue});

  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: EdgeInsets.all(tokens.spacing.xl),
      children: [
        SizedBox(height: tokens.spacing.xl),
        Icon(Icons.fitness_center, size: 64, color: scheme.primary),
        SizedBox(height: tokens.spacing.lg),
        Text(
          'Train. Track. Progress.',
          style: Theme.of(
            context,
          ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
        SizedBox(height: tokens.spacing.sm),
        Text(
          'Virtus keeps every set on your device, shows whether each lift is '
          'actually progressing, and lets you share only what you choose.',
          style: TextStyle(color: scheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        SizedBox(height: tokens.spacing.xl),
        FilledButton(
          key: const Key('onboarding-get-started'),
          onPressed: onContinue,
          child: const Text('Get started'),
        ),
      ],
    );
  }
}

class _SetupPage extends StatelessWidget {
  const _SetupPage({
    required this.goal,
    required this.bodyweight,
    required this.onContinue,
  });

  final TextEditingController goal;
  final TextEditingController bodyweight;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return ListView(
      padding: EdgeInsets.all(tokens.spacing.xl),
      children: [
        Text(
          'Set your baseline',
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        SizedBox(height: tokens.spacing.sm),
        const Text(
          'These are optional and can be changed later in Settings. Bodyweight '
          'makes pull-ups and assisted exercises count correctly in statistics.',
        ),
        SizedBox(height: tokens.spacing.lg),
        TextField(
          key: const Key('onboarding-goal-field'),
          controller: goal,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Workouts per week',
            border: OutlineInputBorder(),
          ),
        ),
        SizedBox(height: tokens.spacing.md),
        TextField(
          key: const Key('onboarding-bodyweight-field'),
          controller: bodyweight,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Bodyweight (kg, optional)',
            border: OutlineInputBorder(),
          ),
        ),
        SizedBox(height: tokens.spacing.xl),
        FilledButton(
          key: const Key('onboarding-continue'),
          onPressed: onContinue,
          child: const Text('Continue'),
        ),
        TextButton(
          key: const Key('onboarding-skip-setup'),
          onPressed: onContinue,
          child: const Text('Skip for now'),
        ),
      ],
    );
  }
}

class _AccountPage extends StatelessWidget {
  const _AccountPage({
    required this.authRepository,
    required this.onSignIn,
    required this.onFinish,
  });

  final AuthRepository authRepository;
  final VoidCallback onSignIn;
  final VoidCallback? onFinish;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;
    final scheme = Theme.of(context).colorScheme;
    final signedIn = authRepository.currentUser != null;

    return ListView(
      padding: EdgeInsets.all(tokens.spacing.xl),
      children: [
        Icon(Icons.cloud_done_outlined, size: 56, color: scheme.primary),
        SizedBox(height: tokens.spacing.lg),
        Text(
          signedIn ? 'Account connected' : 'Sync across devices',
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
        SizedBox(height: tokens.spacing.sm),
        Text(
          signedIn
              ? 'Your workouts will sync when you finish them.'
              : 'Create an account to back up your training, use friends and '
                    'share workouts. The app works fully offline without one.',
          style: TextStyle(color: scheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        SizedBox(height: tokens.spacing.xl),
        if (!signedIn && authRepository.isConfigured)
          OutlinedButton.icon(
            key: const Key('onboarding-sign-in'),
            icon: const Icon(Icons.login),
            label: const Text('Create account or sign in'),
            onPressed: onSignIn,
          ),
        SizedBox(height: tokens.spacing.md),
        FilledButton(
          key: const Key('onboarding-finish'),
          onPressed: onFinish,
          child: const Text('Start training'),
        ),
      ],
    );
  }
}
