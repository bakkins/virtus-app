import 'dart:async';

import 'package:flutter/material.dart';
import 'package:virtus_app/models/auth_user.dart';
import 'package:virtus_app/repositories/auth_repository.dart';
import 'package:virtus_app/screens/privacy_screen.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';

class AccountSection extends StatefulWidget {
  const AccountSection({
    super.key,
    required this.repository,
    this.onSignedIn,
    this.onSignedUp,
  });

  final AuthRepository repository;
  final VoidCallback? onSignedIn;
  final VoidCallback? onSignedUp;

  @override
  State<AccountSection> createState() => _AccountSectionState();
}

class _AccountSectionState extends State<AccountSection> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  StreamSubscription<AuthUser?>? _authSubscription;
  AuthUser? _user;
  bool _busy = false;
  bool _obscurePassword = true;
  bool _acceptedTerms = false;
  String? _error;
  String? _info;

  @override
  void initState() {
    super.initState();
    _emailController.addListener(_onInputChanged);
    _passwordController.addListener(_onInputChanged);
    _confirmController.addListener(_onInputChanged);
    _user = widget.repository.currentUser;
    _authSubscription = widget.repository.authStateChanges().listen(
      (user) {
        if (!mounted) return;
        setState(() {
          _user = user;
          if (user != null) _error = null;
        });
      },
      onError: (Object error) {
        if (!mounted) return;
        setState(() => _error = authErrorMessage(error));
      },
    );
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _emailController.removeListener(_onInputChanged);
    _passwordController.removeListener(_onInputChanged);
    _confirmController.removeListener(_onInputChanged);
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<bool> _runAuth(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });

    try {
      await action();
      return true;
    } on Object catch (error) {
      if (mounted) setState(() => _error = authErrorMessage(error));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signIn() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final success = await _runAuth(
      () => widget.repository.signIn(email: email, password: password),
    );
    if (!success || !mounted) return;

    setState(() {
      _user = widget.repository.currentUser;
      _passwordController.clear();
    });
    widget.onSignedIn?.call();
  }

  Future<void> _signUp() async {
    if (_passwordController.text != _confirmController.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    if (!_acceptedTerms) {
      setState(() {
        _error = 'Accept the privacy notice to create an account.';
      });
      return;
    }

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final success = await _runAuth(
      () => widget.repository.signUp(email: email, password: password),
    );
    if (!success) return;

    final signedInUser = widget.repository.currentUser;
    if (!mounted) {
      if (signedInUser != null) widget.onSignedUp?.call();
      return;
    }

    setState(() {
      _user = signedInUser;
      _passwordController.clear();
      if (signedInUser == null) {
        _info = 'Account created. Check your email to confirm sign-in.';
      }
    });

    if (signedInUser != null) widget.onSignedUp?.call();
  }

  Future<void> _signOut() async {
    final success = await _runAuth(widget.repository.signOut);
    if (!success || !mounted) return;
    setState(() => _user = null);
  }

  Future<void> _resetPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Enter your email first.');
      return;
    }
    final success = await _runAuth(
      () => widget.repository.resetPassword(email),
    );
    if (!success || !mounted) return;
    setState(() => _info = 'Password reset email sent. Check your inbox.');
  }

  void _openPrivacy() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const PrivacyScreen()));
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.repository.isConfigured) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              key: const Key('account-unconfigured'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.cloud_off),
              title: const Text('Online features are not configured'),
              subtitle: const Text(
                'Add SUPABASE_URL and SUPABASE_ANON_KEY to enable Account.',
              ),
            ),
          ],
        ),
      );
    }

    final user = _user;
    if (user != null) {
      return AppCard(
        child: Row(
          children: [
            const Icon(Icons.person),
            SizedBox(width: context.appTokens.spacing.sm),
            Expanded(
              child: Text(
                user.email ?? 'Signed in',
                key: const Key('account-current-email'),
              ),
            ),
            OutlinedButton.icon(
              key: const Key('account-sign-out-button'),
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
              onPressed: _busy ? null : _signOut,
            ),
          ],
        ),
      );
    }

    final tokens = context.appTokens;
    final canSubmit =
        !_busy &&
        _emailController.text.trim().isNotEmpty &&
        _passwordController.text.isNotEmpty;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const Key('account-email-field'),
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Email',
              border: OutlineInputBorder(),
            ),
          ),
          SizedBox(height: tokens.spacing.sm),
          TextField(
            key: const Key('account-password-field'),
            controller: _passwordController,
            obscureText: _obscurePassword,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'Password',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                key: const Key('account-show-password'),
                icon: Icon(
                  _obscurePassword ? Icons.visibility : Icons.visibility_off,
                ),
                tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),
          SizedBox(height: tokens.spacing.sm),
          TextField(
            key: const Key('account-confirm-password-field'),
            controller: _confirmController,
            obscureText: _obscurePassword,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Confirm password',
              border: OutlineInputBorder(),
            ),
          ),
          CheckboxListTile(
            key: const Key('account-terms-checkbox'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _acceptedTerms,
            onChanged: _busy
                ? null
                : (value) => setState(() => _acceptedTerms = value ?? false),
            title: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('I accept the '),
                InkWell(
                  key: const Key('account-privacy-link'),
                  onTap: _openPrivacy,
                  child: Text(
                    'privacy notice',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
                const Text('.'),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const Key('account-forgot-password'),
              onPressed: _busy ? null : _resetPassword,
              child: const Text('Forgot password?'),
            ),
          ),
          if (_error != null) ...[
            SizedBox(height: tokens.spacing.sm),
            Text(
              _error!,
              key: const Key('account-auth-error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (_info != null) ...[
            SizedBox(height: tokens.spacing.sm),
            Text(
              _info!,
              key: const Key('account-auth-info'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          SizedBox(height: tokens.spacing.md),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const Key('account-sign-in-button'),
                  icon: const Icon(Icons.login),
                  label: const Text('Sign in'),
                  onPressed: canSubmit ? _signIn : null,
                ),
              ),
              SizedBox(width: tokens.spacing.sm),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('account-sign-up-button'),
                  icon: const Icon(Icons.person_add_alt),
                  label: const Text('Sign up'),
                  onPressed: canSubmit ? _signUp : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
