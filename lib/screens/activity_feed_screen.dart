import 'package:flutter/material.dart';
import 'package:virtus_app/models/activity.dart';
import 'package:virtus_app/models/friendship.dart';
import 'package:virtus_app/repositories/activity_repository.dart';
import 'package:virtus_app/repositories/profile_content_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/screens/history_detail_screen.dart';
import 'package:virtus_app/screens/member_profile_screen.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/activity/activity_record_card.dart';
import 'package:virtus_app/widgets/activity/activity_workout_card.dart';
import 'package:virtus_app/widgets/activity/workout_comments_sheet.dart';
import 'package:virtus_app/widgets/common/section_title.dart';

class ActivityFeedScreen extends StatefulWidget {
  const ActivityFeedScreen({
    super.key,
    required this.repository,
    this.profileContentRepository = const NoopProfileContentRepository(),
    this.routineRepository,
    this.embedded = false,
  });

  final ActivityRepository repository;
  final ProfileContentRepository profileContentRepository;
  final RoutineRepository? routineRepository;

  /// Renders only the feed so it can live inside another page.
  final bool embedded;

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
      builder: (_) => WorkoutCommentsSheet(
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
    final body = _buildBody(context);
    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('Activity')),
      body: body,
    );
  }

  Widget _buildBody(BuildContext context) {
    final tokens = context.appTokens;
    final feed = _feed;

    return _loading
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
                        ActivityWorkoutCard(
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
                        ActivityRecordCard(
                          record: record,
                          onTapActor: () => _openActor(record.actor),
                        ),
                  ],
                ],
              ],
            ),
          );
  }
}
