import 'package:flutter/material.dart';
import 'package:virtus_app/models/friendship.dart';
import 'package:virtus_app/widgets/user_avatar.dart';

class ActivityActorHeader extends StatelessWidget {
  const ActivityActorHeader({
    super.key,
    required this.actor,
    required this.onTap,
    this.detail,
  });

  final FriendUser actor;
  final VoidCallback onTap;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = actor.displayName.trim().isEmpty
        ? actor.handle
        : actor.displayName;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        children: [
          ActivityActorAvatar(actor: actor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                if (actor.username != null && actor.username!.isNotEmpty)
                  Text(
                    '@${actor.username}',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (detail != null && detail!.isNotEmpty)
            Text(detail!, style: TextStyle(color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class ActivityActorAvatar extends StatelessWidget {
  const ActivityActorAvatar({super.key, required this.actor});

  final FriendUser actor;

  @override
  Widget build(BuildContext context) {
    return UserAvatar(
      url: actor.avatarUrl,
      initials: actor.initials,
      radius: 20,
    );
  }
}
