import 'dart:async';

import 'package:flutter/material.dart';
import 'package:virtus_app/models/auth_user.dart';
import 'package:virtus_app/repositories/auth_repository.dart';
import 'package:virtus_app/repositories/sync_repository.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';

class SyncSection extends StatefulWidget {
  const SyncSection({
    super.key,
    required this.authRepository,
    required this.syncRepository,
  });

  final AuthRepository authRepository;
  final SyncRepository syncRepository;

  @override
  State<SyncSection> createState() => _SyncSectionState();
}

class _SyncSectionState extends State<SyncSection> {
  StreamSubscription<AuthUser?>? _subscription;
  AuthUser? _user;
  DateTime? _lastSyncAt;
  String? _message;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _user = widget.authRepository.currentUser;
    _subscription = widget.authRepository.authStateChanges().listen(
      _onAuthChanged,
    );
    _loadLastSync();
    if (_user != null) _sync();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _loadLastSync() async {
    final value = await widget.syncRepository.lastSyncAt();
    if (!mounted) return;
    setState(() => _lastSyncAt = value);
  }

  void _onAuthChanged(AuthUser? user) {
    final wasSignedOut = _user == null;
    if (!mounted) return;
    setState(() {
      _user = user;
      if (user == null) {
        _message = null;
        _lastSyncAt = null;
      }
    });

    if (user == null) return;
    _loadLastSync();
    if (wasSignedOut) _sync();
  }

  Future<void> _sync() async {
    if (!widget.syncRepository.isAvailable) return;
    setState(() {
      _busy = true;
      _message = null;
    });

    try {
      final result = await widget.syncRepository.syncNow();
      if (!mounted) return;
      setState(() => _message = result.message);
      await _loadLastSync();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _message = syncErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _subtitle {
    final user = _user;
    if (user == null || !widget.syncRepository.isAvailable) {
      return 'Sign in to sync workouts, routines and exercises';
    }
    final last = _lastSyncAt;
    if (last == null) return 'Not synced yet';
    final local = last.toLocal();
    return 'Last synced ${MaterialLocalizations.of(context).formatMediumDate(local)}';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;
    final canSync = _user != null && widget.syncRepository.isAvailable;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            key: const Key('sync-section'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.cloud_sync),
            title: const Text('Online sync'),
            subtitle: Text(_subtitle),
            trailing: canSync
                ? IconButton(
                    key: const Key('sync-now-button'),
                    icon: const Icon(Icons.sync),
                    tooltip: 'Sync now',
                    onPressed: _busy ? null : _sync,
                  )
                : null,
          ),
          if (_busy) const LinearProgressIndicator(minHeight: 2),
          if (_message != null) ...[
            SizedBox(height: tokens.spacing.sm),
            Text(
              _message!,
              key: const Key('sync-status'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
