import 'package:flutter/material.dart';
import 'package:virtus_app/models/activity.dart';
import 'package:virtus_app/repositories/activity_repository.dart';
import 'package:virtus_app/widgets/activity/activity_actor_header.dart';

class WorkoutCommentsSheet extends StatefulWidget {
  const WorkoutCommentsSheet({
    super.key,
    required this.repository,
    required this.workout,
    required this.onCountChanged,
  });

  final ActivityRepository repository;
  final ActivityWorkout workout;
  final ValueChanged<int> onCountChanged;

  @override
  State<WorkoutCommentsSheet> createState() => WorkoutCommentsSheetState();
}

class WorkoutCommentsSheetState extends State<WorkoutCommentsSheet> {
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
          ActivityActorAvatar(actor: comment.author),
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
