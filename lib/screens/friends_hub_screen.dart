import 'package:flutter/material.dart';
import 'package:virtus_app/app/app_services.dart';
import 'package:virtus_app/screens/activity_feed_screen.dart';
import 'package:virtus_app/screens/friends_screen.dart';

/// Bottom-bar destination combining friend activity and friend management.
class FriendsHubScreen extends StatefulWidget {
  const FriendsHubScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<FriendsHubScreen> createState() => _FriendsHubScreenState();
}

class _FriendsHubScreenState extends State<FriendsHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final services = widget.services;

    return Column(
      children: [
        TabBar(
          controller: _tabs,
          tabs: const [
            Tab(key: Key('friends-tab-feed'), text: 'Feed'),
            Tab(key: Key('friends-tab-list'), text: 'Friends'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              ActivityFeedScreen(
                repository: services.activityRepository,
                profileContentRepository: services.profileContentRepository,
                routineRepository: services.routineRepository,
                embedded: true,
              ),
              FriendsScreen(
                repository: services.friendsRepository,
                profileContentRepository: services.profileContentRepository,
                routineRepository: services.routineRepository,
                embedded: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
