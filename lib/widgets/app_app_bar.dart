import 'package:flutter/material.dart';
import 'package:virtus_app/models/user_profile.dart';

enum HomeSection { home, statistics, settings }

class AppAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AppAppBar({
    super.key,
    required this.section,
    this.profile = UserProfile.empty,
    this.onFinish,
    this.onHistory,
    this.onRoutines,
    this.onProfile,
  });

  final HomeSection section;
  final UserProfile profile;
  final VoidCallback? onFinish;
  final VoidCallback? onHistory;
  final VoidCallback? onRoutines;
  final VoidCallback? onProfile;

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text(_titleFor(section)),
      actions: [
        if (section == HomeSection.home) ...[
          IconButton(
            key: const Key('routines-button'),
            icon: const Icon(Icons.playlist_play),
            tooltip: 'Routines',
            onPressed: onRoutines,
          ),
          IconButton(
            key: const Key('finish-workout-button'),
            icon: const Icon(Icons.check),
            tooltip: 'Finish workout',
            onPressed: onFinish,
          ),
          IconButton(
            key: const Key('history-button'),
            icon: const Icon(Icons.history),
            tooltip: 'History',
            onPressed: onHistory,
          ),
        ],
        IconButton(
          key: const Key('profile-button'),
          tooltip: 'Profile',
          onPressed: onProfile,
          icon: _ProfileAvatar(profile: profile),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  static String _titleFor(HomeSection section) => switch (section) {
    HomeSection.home => 'Workout',
    HomeSection.statistics => 'Statistics',
    HomeSection.settings => 'Settings',
  };

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final url = profile.avatarUrl;
    final initials = Text(
      profile.initials,
      key: const Key('profile-avatar-initials'),
      style: TextStyle(
        color: scheme.onPrimaryContainer,
        fontSize: 13,
        fontWeight: FontWeight.bold,
      ),
    );

    return CircleAvatar(
      radius: 16,
      backgroundColor: scheme.primaryContainer,
      child: url == null || url.isEmpty
          ? initials
          : ClipOval(
              child: Image(
                image: NetworkImage(url),
                width: 32,
                height: 32,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => initials,
              ),
            ),
    );
  }
}
