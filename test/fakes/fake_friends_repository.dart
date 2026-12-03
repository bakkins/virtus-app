import 'package:virtus_app/models/friendship.dart';
import 'package:virtus_app/repositories/friends_repository.dart';

class FakeFriendsRepository implements FriendsRepository {
  FakeFriendsRepository({
    this.available = true,
    List<FriendUser> friends = const [],
    List<FriendUser> requests = const [],
    List<FriendUser> searchResults = const [],
  }) : _friends = [...friends],
       _requests = [...requests],
       _searchResults = [...searchResults];

  bool available;
  final List<FriendUser> _friends;
  final List<FriendUser> _requests;
  final List<FriendUser> _searchResults;

  int sendCount = 0;
  int acceptCount = 0;
  int declineCount = 0;
  int cancelCount = 0;
  int removeCount = 0;
  String? lastSentUserId;
  String? lastActionId;
  String? lastQuery;

  List<FriendUser> get friends => List.unmodifiable(_friends);
  List<FriendUser> get requests => List.unmodifiable(_requests);

  @override
  bool get isAvailable => available;

  @override
  Future<List<FriendUser>> loadFriends() async => [..._friends];

  @override
  Future<List<FriendUser>> loadRequests() async => [..._requests];

  @override
  Future<List<FriendUser>> searchUsers(String query) async {
    lastQuery = query;
    return [..._searchResults];
  }

  @override
  Future<void> sendRequest(String userId) async {
    sendCount++;
    lastSentUserId = userId;
  }

  @override
  Future<void> acceptRequest(String friendshipId) async {
    acceptCount++;
    lastActionId = friendshipId;
    _requests.removeWhere((r) => r.friendshipId == friendshipId);
  }

  @override
  Future<void> declineRequest(String friendshipId) async {
    declineCount++;
    lastActionId = friendshipId;
    _requests.removeWhere((r) => r.friendshipId == friendshipId);
  }

  @override
  Future<void> cancelRequest(String friendshipId) async {
    cancelCount++;
    lastActionId = friendshipId;
    _requests.removeWhere((r) => r.friendshipId == friendshipId);
  }

  @override
  Future<void> removeFriend(String friendshipId) async {
    removeCount++;
    lastActionId = friendshipId;
    _friends.removeWhere((f) => f.friendshipId == friendshipId);
  }
}
