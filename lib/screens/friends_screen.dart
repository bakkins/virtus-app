import 'package:flutter/material.dart';
import 'package:virtus_app/models/friendship.dart';
import 'package:virtus_app/repositories/friends_repository.dart';
import 'package:virtus_app/repositories/profile_content_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/screens/member_profile_screen.dart';
import 'package:virtus_app/theme/theme_extensions.dart';
import 'package:virtus_app/widgets/common/app_card.dart';
import 'package:virtus_app/widgets/common/section_title.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({
    super.key,
    required this.repository,
    this.profileContentRepository = const NoopProfileContentRepository(),
    this.routineRepository,
  });

  final FriendsRepository repository;
  final ProfileContentRepository profileContentRepository;
  final RoutineRepository? routineRepository;

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final TextEditingController _searchController = TextEditingController();

  List<FriendUser> _friends = const [];
  List<FriendUser> _requests = const [];
  List<FriendUser> _searchResults = const [];
  bool _loading = true;
  bool _busy = false;
  bool _searched = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _message = null);
    try {
      final results = await Future.wait([
        widget.repository.loadFriends(),
        widget.repository.loadRequests(),
      ]);
      if (!mounted) return;
      setState(() {
        _friends = results[0];
        _requests = results[1];
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _message = friendErrorMessage(error);
      });
    }
  }

  Future<void> _search() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      setState(() {
        _searchResults = const [];
        _searched = false;
      });
      return;
    }

    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final results = await widget.repository.searchUsers(query);
      if (!mounted) return;
      setState(() {
        _searchResults = results;
        _searched = true;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _message = friendErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(success)));
      await _load();
      if (_searched) await _search();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _message = friendErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;
    final incoming = _requests.where((r) => r.incoming).toList();
    final outgoing = _requests.where((r) => !r.incoming).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Friends')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                key: const Key('friends-list'),
                padding: tokens.screenPadding,
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (!widget.repository.isAvailable)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 16),
                      child: Text('Sign in to add friends.'),
                    ),
                  AppCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('friend-search-field'),
                            controller: _searchController,
                            textInputAction: TextInputAction.search,
                            autocorrect: false,
                            onSubmitted: (_) => _search(),
                            decoration: const InputDecoration(
                              labelText: 'Search by username or name',
                              prefixText: '@',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          key: const Key('friend-search-button'),
                          icon: const Icon(Icons.search),
                          tooltip: 'Search',
                          onPressed: _busy ? null : _search,
                        ),
                      ],
                    ),
                  ),
                  if (_message != null) ...[
                    SizedBox(height: tokens.spacing.sm),
                    Text(
                      _message!,
                      key: const Key('friends-status'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  if (_searched) ...[
                    SizedBox(height: tokens.spacing.md),
                    const SectionTitle(
                      'Search results',
                      style: SectionTitleStyle.compact,
                    ),
                    SizedBox(height: tokens.spacing.sm),
                    if (_searchResults.isEmpty)
                      const Text('No matching people found')
                    else
                      for (final user in _searchResults) _candidateTile(user),
                  ],
                  if (incoming.isNotEmpty) ...[
                    SizedBox(height: tokens.spacing.md),
                    const SectionTitle(
                      'Requests',
                      style: SectionTitleStyle.compact,
                    ),
                    SizedBox(height: tokens.spacing.sm),
                    for (final user in incoming)
                      _requestTile(user, incoming: true),
                  ],
                  if (outgoing.isNotEmpty) ...[
                    SizedBox(height: tokens.spacing.md),
                    const SectionTitle(
                      'Sent',
                      style: SectionTitleStyle.compact,
                    ),
                    SizedBox(height: tokens.spacing.sm),
                    for (final user in outgoing)
                      _requestTile(user, incoming: false),
                  ],
                  SizedBox(height: tokens.spacing.md),
                  const SectionTitle(
                    'Friends',
                    style: SectionTitleStyle.compact,
                  ),
                  SizedBox(height: tokens.spacing.sm),
                  if (_friends.isEmpty)
                    const Text('No friends yet')
                  else
                    for (final friend in _friends) _friendTile(friend),
                ],
              ),
            ),
    );
  }

  Widget _candidateTile(FriendUser user) {
    final status = user.status;
    final Widget trailing;
    if (status == FriendshipStatus.accepted) {
      trailing = const Text('Friends');
    } else if (status == FriendshipStatus.pending) {
      trailing = Text(user.incoming ? 'Respond below' : 'Requested');
    } else {
      trailing = FilledButton(
        key: ValueKey('friend-add-${user.id}'),
        onPressed: _busy
            ? null
            : () => _run(
                () => widget.repository.sendRequest(user.id),
                'Friend request sent',
              ),
        child: const Text('Add'),
      );
    }

    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: _Avatar(user: user),
        title: Text(user.handle),
        subtitle: Text(user.displayName),
        trailing: trailing,
      ),
    );
  }

  Widget _requestTile(FriendUser user, {required bool incoming}) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: _Avatar(user: user),
        title: Text(user.handle),
        subtitle: Text(incoming ? 'Wants to be friends' : 'Request sent'),
        trailing: incoming
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    key: ValueKey('friend-decline-${user.friendshipId}'),
                    icon: const Icon(Icons.close),
                    tooltip: 'Decline',
                    onPressed: _busy
                        ? null
                        : () => _run(
                            () => widget.repository.declineRequest(
                              user.friendshipId!,
                            ),
                            'Request declined',
                          ),
                  ),
                  IconButton(
                    key: ValueKey('friend-accept-${user.friendshipId}'),
                    icon: const Icon(Icons.check),
                    tooltip: 'Accept',
                    onPressed: _busy
                        ? null
                        : () => _run(
                            () => widget.repository.acceptRequest(
                              user.friendshipId!,
                            ),
                            'Friend request accepted',
                          ),
                  ),
                ],
              )
            : TextButton(
                key: ValueKey('friend-cancel-${user.friendshipId}'),
                onPressed: _busy
                    ? null
                    : () => _run(
                        () =>
                            widget.repository.cancelRequest(user.friendshipId!),
                        'Request cancelled',
                      ),
                child: const Text('Cancel'),
              ),
      ),
    );
  }

  Widget _friendTile(FriendUser friend) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: _Avatar(user: friend),
        title: Text(friend.handle),
        subtitle: Text(friend.displayName),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => MemberProfileScreen(
              userId: friend.id,
              repository: widget.profileContentRepository,
              routineRepository: widget.routineRepository,
              fallbackName: friend.displayName,
            ),
          ),
        ),
        trailing: IconButton(
          key: ValueKey('friend-remove-${friend.friendshipId}'),
          icon: const Icon(Icons.person_remove_outlined),
          tooltip: 'Remove friend',
          onPressed: _busy
              ? null
              : () => _run(
                  () => widget.repository.removeFriend(friend.friendshipId!),
                  'Friend removed',
                ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.user});

  final FriendUser user;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initials = Text(
      user.initials,
      style: TextStyle(
        color: scheme.onPrimaryContainer,
        fontWeight: FontWeight.bold,
      ),
    );

    return CircleAvatar(
      radius: 20,
      backgroundColor: scheme.primaryContainer,
      child: user.avatarUrl == null || user.avatarUrl!.isEmpty
          ? initials
          : ClipOval(
              child: Image(
                image: NetworkImage(user.avatarUrl!),
                width: 40,
                height: 40,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => initials,
              ),
            ),
    );
  }
}
