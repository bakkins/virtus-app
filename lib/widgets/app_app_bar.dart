import 'package:flutter/material.dart';

enum HomeSection { home, statistics, settings }

class AppAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AppAppBar({
    super.key,
    required this.section,
    this.onFinish,
    this.onHistory,
    this.onRoutines,
  });

  final HomeSection section;
  final VoidCallback? onFinish;
  final VoidCallback? onHistory;
  final VoidCallback? onRoutines;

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
