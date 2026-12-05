import 'package:flutter/material.dart';
import 'package:virtus_app/models/activity.dart';
import 'package:virtus_app/models/friendship.dart';
import 'package:virtus_app/repositories/activity_repository.dart';
import 'package:virtus_app/repositories/profile_content_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/screens/history_detail_screen.dart';
import 'package:virtus_app/screens/member_profile_screen.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';
import 'package:virtus_app/widgets/common/section_title.dart';

class ActivityFeedScreen extends StatefulWidget {
  const ActivityFeedScreen({
    super.key,
    required this.repository,
    this.profileContentRepository = const NoopProfileContentRepository(),
    this.routineRepository,
  });

  final ActivityRepository repository;
  final ProfileContentRepository profileContentRepository;
  final RoutineRepository? routineRepository;

  @override
  State<ActivityFeedScreen> createState() => _ActivityFeedScreenState();
}

class _ActivityFeedScreenState extends State<ActivityFeedScreen> {
  ActivityFeed? _feed;
  bool _loading = true;
  String? _message;
  String? _openingWorkoutId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!widget.repository.isAvailable) {
      setState(() {
        _feed = ActivityFeed.empty;
        _loading = false;
        _message = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      final feed = await widget.repository.loadFeed();
      if (!mounted) return;
      setState(() {
        _feed = feed;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _message = activityErrorMessage(error);
      });
    }
  }

  Future<void> _toggleLike(ActivityWorkout workout) async {
    final liked = !workout.likedByMe;
    final nextCount = liked
        ? workout.likeCount + 1
        : (workout.likeCount > 0 ? workout.likeCount - 1 : 0);

    _replaceWorkout(workout.copyWith(likedByMe: liked, likeCount: nextCount));

    try {
      await widget.repository.setLike(workoutId: workout.id, liked: liked);
    } on Object catch (error) {
      if (!mounted) return;
      _replaceWorkout(workout);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(activityErrorMessage(error))));
    }
  }

  void _replaceWorkout(ActivityWorkout workout) {
    final feed = _feed;
    if (feed == null) return;
    setState(() {
      _feed = ActivityFeed(
        workouts: [
          for (final item in feed.workouts)
            item.id == workout.id ? workout : item,
        ],
        records: feed.records,
      );
    });
  }

  void _setCommentCount(String workoutId, int count) {
    final feed = _feed;
    if (feed == null) return;
    setState(() {
      _feed = ActivityFeed(
        workouts: [
          for (final item in feed.workouts)
            item.id == workoutId ? item.copyWith(commentCount: count) : item,
        ],
        records: feed.records,
      );
    });
  }

  Future<void> _openComments(ActivityWorkout workout) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _WorkoutCommentsSheet(
        repository: widget.repository,
        workout: workout,
        onCountChanged: (count) => _setCommentCount(workout.id, count),
      ),
    );
  }

  Future<void> _openWorkout(ActivityWorkout workout) async {
    if (!workout.showDetails) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("This workout's details are private")),
      );
      return;
    }

    setState(() => _openingWorkoutId = workout.id);
    try {
      final detail = await widget.profileContentRepository.loadWorkoutDetail(
        workout.id,
      );
      if (!mounted) return;
      if (detail == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load this workout')),
        );
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => HistoryDetailScreen(workout: detail)),
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(profileContentErrorMessage(error))),
      );
    } finally {
      if (mounted) setState(() => _openingWorkoutId = null);
    }
  }

  Future<void> _openActor(FriendUser actor) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MemberProfileScreen(
          userId: actor.id,
          repository: widget.profileContentRepository,
          routineRepository: widget.routineRepository,
          fallbackName: actor.displayName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;
    final feed = _feed;

    return Scaffold(
      appBar: AppBar(title: const Text('Activity')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                key: const Key('activity-list'),
                padding: tokens.screenPadding,
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (!widget.repository.isAvailable)
                    const Text('Sign in to see friend activity.')
                  else ...[
                    if (_message != null)
                      Text(
                        _message!,
                        key: const Key('activity-status'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      )
                    else if (feed == null || feed.isEmpty)
                      const Text(
                        'No friend activity yet. Add friends to see their '
                        'shared workouts and personal records.',
                      )
                    else ...[
                      const SectionTitle(
                        'Friend workouts',
                        style: SectionTitleStyle.compact,
                      ),
                      SizedBox(height: tokens.spacing.sm),
                      if (feed.workouts.isEmpty)
                        const Text('No shared workouts yet')
                      else
                        for (final workout in feed.workouts)
                          _WorkoutActivityCard(
                            workout: workout,
                            opening: _openingWorkoutId == workout.id,
                            onTapActor: () => _openActor(workout.actor),
                            onTapWorkout: () => _openWorkout(workout),
                            onToggleLike: () => _toggleLike(workout),
                            onTapComments: () => _openComments(workout),
                          ),
                      SizedBox(height: tokens.spacing.lg),
                      const SectionTitle(
                        'Friend personal records',
                        style: SectionTitleStyle.compact,
                      ),
                      SizedBox(height: tokens.spacing.sm),
                      if (feed.records.isEmpty)
                        const Text('No shared personal records yet')
                      else
                        for (final record in feed.records)
                          _RecordActivityCard(
                            record: record,
                            onTapActor: () => _openActor(record.actor),
                          ),
                    ],
                  ],
                ],
              ),
            ),
    );
  }
}

class _WorkoutActivityCard extends StatelessWidget {
  const _WorkoutActivityCard({
    required this.workout,
    required this.opening,
    required this.onTapActor,
    required this.onTapWorkout,
    required this.onToggleLike,
    required this.onTapComments,
  });

  final ActivityWorkout workout;
  final bool opening;
  final VoidCallback onTapActor;
  final VoidCallback onTapWorkout;
  final VoidCallback onToggleLike;
  final VoidCallback onTapComments;

  String _volume(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final date = MaterialLocalizations.of(
      context,
    ).formatMediumDate(workout.date);

    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ActorHeader(actor: workout.actor, detail: date, onTap: onTapActor),
          const SizedBox(height: 10),
          InkWell(
            key: ValueKey('activity-workout-${workout.id}'),
            onTap: onTapWorkout,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    workout.name,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${workout.exerciseCount} exercises · '
                    '${workout.setCount} sets · '
                    '${_volume(workout.totalVolume)} kg',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              IconButton(
                key: ValueKey('activity-like-${workout.id}'),
                icon: Icon(
                  workout.likedByMe ? Icons.favorite : Icons.favorite_border,
                ),
                color: workout.likedByMe ? scheme.primary : null,
                tooltip: workout.likedByMe ? 'Unlike' : 'Like',
                onPressed: onToggleLike,
              ),
              Text(
                '${workout.likeCount}',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(width: 8),
              IconButton(
                key: ValueKey('activity-comments-${workout.id}'),
                icon: const Icon(Icons.mode_comment_outlined),
                tooltip: 'Comments',
                onPressed: onTapComments,
              ),
              Text(
                '${workout.commentCount}',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const Spacer(),
              if (opening)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (!workout.showDetails)
                Icon(
                  Icons.lock_outline,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecordActivityCard extends StatelessWidget {
  const _RecordActivityCard({required this.record, required this.onTapActor});

  final ActivityRecord record;
  final VoidCallback onTapActor;

  String _weight(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ActorHeader(actor: record.actor, onTap: onTapActor),
          const SizedBox(height: 10),
          Text(
            '${record.exerciseName} PR',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Best e1RM ${_weight(record.bestE1rm)} kg '
            '(${_weight(record.bestE1rmWeight)} × ${record.bestE1rmReps})',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          Text(
            'Top set ${_weight(record.bestWeight)} kg × '
            '${record.bestWeightReps}',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _ActorHeader extends StatelessWidget {
  const _ActorHeader({required this.actor, required this.onTap, this.detail});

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
          _ActorAvatar(actor: actor),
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

class _ActorAvatar extends StatelessWidget {
  const _ActorAvatar({required this.actor});

  final FriendUser actor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initials = Text(
      actor.initials,
      style: TextStyle(
        color: scheme.onPrimaryContainer,
        fontWeight: FontWeight.bold,
      ),
    );

    return CircleAvatar(
      radius: 20,
      backgroundColor: scheme.primaryContainer,
      child: actor.avatarUrl == null || actor.avatarUrl!.isEmpty
          ? initials
          : ClipOval(
              child: Image(
                image: NetworkImage(actor.avatarUrl!),
                width: 40,
                height: 40,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => initials,
              ),
            ),
    );
  }
}

class _WorkoutCommentsSheet extends StatefulWidget {
  const _WorkoutCommentsSheet({
    required this.repository,
    required this.workout,
    required this.onCountChanged,
  });

  final ActivityRepository repository;
  final ActivityWorkout workout;
  final ValueChanged<int> onCountChanged;

  @override
  State<_WorkoutCommentsSheet> createState() => _WorkoutCommentsSheetState();
}

class _WorkoutCommentsSheetState extends State<_WorkoutCommentsSheet> {
  final TextEditingController _controller = TextEditingController();
  List<WorkoutComment>? _comments;
  bool _loading = true;
  bool _sending = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final comments = await widget.repository.loadComments(widget.workout.id);
      if (!mounted) return;
      setState(() {
        _comments = comments;
        _loading = false;
        _message = null;
      });
      widget.onCountChanged(comments.length);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _message = activityErrorMessage(error);
      });
    }
  }

  Future<void> _send() async {
    final body = _controller.text.trim();
    if (body.isEmpty || _sending) return;

    setState(() => _sending = true);
    try {
      final comment = await widget.repository.addComment(
        workoutId: widget.workout.id,
        body: body,
      );
      if (!mounted) return;
      setState(() {
        _comments = [...?_comments, comment];
        _sending = false;
        _message = null;
      });
      _controller.clear();
      widget.onCountChanged(_comments?.length ?? 0);
      FocusScope.of(context).unfocus();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(activityErrorMessage(error))));
    }
  }

  Future<void> _delete(WorkoutComment comment) async {
    try {
      await widget.repository.deleteComment(comment.id);
      if (!mounted) return;
      setState(() {
        _comments = [
          for (final item in _comments ?? const <WorkoutComment>[])
            if (item.id != comment.id) item,
        ];
        _message = null;
      });
      widget.onCountChanged(_comments?.length ?? 0);
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(activityErrorMessage(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final available = media.size.height - media.viewInsets.bottom;
    final height = (available * 0.8).clamp(240.0, media.size.height * 0.85);

    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: height.toDouble(),
        child: Column(
          key: const Key('workout-comments-sheet'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Comments',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          widget.workout.name,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (_comments != null)
                    Text(
                      '${_comments!.length}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(child: _buildBody(context)),
            const Divider(height: 1),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('comment-input'),
                        controller: _controller,
                        minLines: 1,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          hintText: 'Add a comment',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      key: const Key('comment-send'),
                      tooltip: 'Send',
                      onPressed: _sending ? null : _send,
                      icon: _sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final message = _message;
    if (message != null && _comments == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            message,
            key: const Key('comment-status'),
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      );
    }

    final comments = _comments ?? const <WorkoutComment>[];
    if (comments.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('No comments yet. Start the conversation.'),
        ),
      );
    }

    return ListView.builder(
      key: const Key('comment-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      itemCount: comments.length,
      itemBuilder: (context, index) {
        final comment = comments[index];
        return _CommentTile(
          comment: comment,
          onDelete: comment.canDelete ? () => _delete(comment) : null,
        );
      },
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({required this.comment, this.onDelete});

  final WorkoutComment comment;
  final VoidCallback? onDelete;

  String _authorName() {
    final name = comment.author.displayName.trim().isEmpty
        ? comment.author.handle
        : comment.author.displayName.trim();
    return comment.isMine ? '$name (you)' : name;
  }

  String _when(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final value = comment.createdAt.toLocal();
    final now = DateTime.now();
    if (value.year == now.year &&
        value.month == now.month &&
        value.day == now.day) {
      return localizations.formatTimeOfDay(
        TimeOfDay.fromDateTime(value),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );
    }
    return localizations.formatMediumDate(value);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ActorAvatar(actor: comment.author),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _authorName(),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _when(context),
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (onDelete != null)
                      IconButton(
                        key: ValueKey('comment-delete-${comment.id}'),
                        icon: const Icon(Icons.delete_outline),
                        iconSize: 18,
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Delete comment',
                        onPressed: onDelete,
                      ),
                  ],
                ),
                Text(comment.body, style: TextStyle(color: scheme.onSurface)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
