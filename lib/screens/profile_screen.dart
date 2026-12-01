import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:virtus_app/models/auth_user.dart';
import 'package:virtus_app/models/user_profile.dart';
import 'package:virtus_app/repositories/auth_repository.dart';
import 'package:virtus_app/repositories/profile_repository.dart';
import 'package:virtus_app/services/image_picker_service.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.profileRepository,
    required this.authRepository,
    required this.imagePicker,
  });

  final ProfileRepository profileRepository;
  final AuthRepository authRepository;
  final ImagePickerService imagePicker;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();

  StreamSubscription<AuthUser?>? _authSubscription;
  UserProfile _profile = UserProfile.empty;
  AuthUser? _user;
  Uint8List? _pendingAvatarBytes;
  String? _pendingAvatarExtension;
  bool _loading = true;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _user = widget.authRepository.currentUser;
    _authSubscription = widget.authRepository.authStateChanges().listen((
      user,
    ) {
      if (!mounted) return;
      setState(() => _user = user);
      if (user != null) _syncFromRemote();
    });
    _load();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _nameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final profile = await widget.profileRepository.load();
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _nameController.text = profile.displayName;
      _bioController.text = profile.bio;
      _loading = false;
    });
  }

  Future<void> _syncFromRemote() async {
    if (!widget.profileRepository.isAvailable) return;
    final profile = await widget.profileRepository.syncFromRemote();
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _nameController.text = profile.displayName;
      _bioController.text = profile.bio;
    });
  }

  Future<void> _pickAvatar() async {
    setState(() => _message = null);
    final picked = await widget.imagePicker.pickAvatar();
    if (picked == null || !mounted) return;
    setState(() {
      _pendingAvatarBytes = picked.bytes;
      _pendingAvatarExtension = picked.extension;
    });
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _message = null;
    });

    try {
      var avatarUrl = _profile.avatarUrl;
      final bytes = _pendingAvatarBytes;
      if (bytes != null) {
        avatarUrl = await widget.profileRepository.uploadAvatar(
          bytes,
          extension: _pendingAvatarExtension ?? 'jpg',
        );
      }

      final updated = _profile.copyWith(
        displayName: _nameController.text.trim(),
        bio: _bioController.text.trim(),
        avatarUrl: avatarUrl,
      );
      await widget.profileRepository.save(updated);
      if (!mounted) return;

      setState(() {
        _profile = updated;
        _pendingAvatarBytes = null;
        _pendingAvatarExtension = null;
        _message = _user == null
            ? 'Profile saved on this device'
            : 'Profile saved';
      });
      Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _message = profileErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            key: const Key('profile-save-button'),
            icon: const Icon(Icons.save),
            tooltip: 'Save profile',
            onPressed: _busy || _loading ? null : _save,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              key: const Key('profile-form'),
              padding: tokens.screenPadding,
              children: [
                AppCard(
                  child: Column(
                    children: [
                      _AvatarPreview(
                        url: _profile.avatarUrl,
                        bytes: _pendingAvatarBytes,
                        initials: _profile.initials,
                      ),
                      SizedBox(height: tokens.spacing.sm),
                      OutlinedButton.icon(
                        key: const Key('profile-pick-avatar-button'),
                        icon: const Icon(Icons.photo_camera),
                        label: const Text('Change photo'),
                        onPressed: _busy ? null : _pickAvatar,
                      ),
                      if (_profile.avatarUrl != null &&
                          _pendingAvatarBytes == null)
                        TextButton(
                          key: const Key('profile-remove-avatar-button'),
                          onPressed: _busy
                              ? null
                              : () async {
                                  await widget.profileRepository.save(
                                    _profile.copyWith(avatarUrl: null),
                                  );
                                  if (!mounted) return;
                                  setState(() {
                                    _profile = _profile.copyWith(
                                      avatarUrl: null,
                                    );
                                  });
                                },
                          child: const Text('Remove photo'),
                        ),
                    ],
                  ),
                ),
                SizedBox(height: tokens.spacing.md),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        key: const Key('profile-name-field'),
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Display name',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      SizedBox(height: tokens.spacing.md),
                      TextField(
                        key: const Key('profile-bio-field'),
                        controller: _bioController,
                        maxLines: 4,
                        maxLength: 300,
                        decoration: const InputDecoration(
                          labelText: 'Bio',
                          border: OutlineInputBorder(),
                          alignLabelWithHint: true,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: tokens.spacing.md),
                ListTile(
                  key: const Key('profile-account-status'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    _user == null ? Icons.cloud_off : Icons.cloud_done,
                  ),
                  title: Text(
                    _user == null
                        ? 'Not signed in'
                        : 'Signed in as ${_user?.email ?? 'account'}',
                  ),
                  subtitle: Text(
                    _user == null
                        ? 'Profile is saved on this device only'
                        : 'Profile syncs when you sign in and save',
                  ),
                ),
                if (_message != null) ...[
                  SizedBox(height: tokens.spacing.sm),
                  Text(
                    _message!,
                    key: const Key('profile-status'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _AvatarPreview extends StatelessWidget {
  const _AvatarPreview({
    required this.url,
    required this.bytes,
    required this.initials,
  });

  final String? url;
  final Uint8List? bytes;
  final String initials;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initialsWidget = Text(
      initials,
      key: const Key('profile-avatar-initials'),
      style: TextStyle(
        color: scheme.onPrimaryContainer,
        fontSize: 32,
        fontWeight: FontWeight.bold,
      ),
    );

    final ImageProvider? image = bytes != null
        ? MemoryImage(bytes!)
        : (url != null && url!.isNotEmpty ? NetworkImage(url!) : null);

    return CircleAvatar(
      radius: 48,
      backgroundColor: scheme.primaryContainer,
      child: image == null
          ? initialsWidget
          : ClipOval(
              child: Image(
                image: image,
                width: 96,
                height: 96,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => initialsWidget,
              ),
            ),
    );
  }
}
