import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'user_profile_screen.dart';

class NetworkTab extends StatefulWidget {
  const NetworkTab({super.key});

  @override
  State<NetworkTab> createState() => _NetworkTabState();
}

class _NetworkTabState extends State<NetworkTab> {
  final supabase = Supabase.instance.client;
  
  List<Map<String, dynamic>> _mutuals = [];
  List<Map<String, dynamic>> _globalSuggestions = [];
  List<Map<String, dynamic>> _searchResults = [];
  
  final Set<String> _followedIds = {};
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    await _fetchCurrentFollowings();
    await _fetchMutuals();
    await _fetchGlobalSuggestions();
  }

  Future<void> _fetchCurrentFollowings() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;
      final data = await supabase.from('followers').select('following_id').eq('follower_id', user.id);
      if (mounted) {
        setState(() {
          _followedIds.clear();
          for (var row in data) {
            _followedIds.add(row['following_id'].toString());
          }
        });
      }
    } catch (e) {
      debugPrint("Error fetching existing follows: $e");
    }
  }

  Future<void> _fetchMutuals() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;

      final List<dynamic> data = await supabase.rpc(
        'get_mutuals', 
        params: {'viewer_id': user.id}
      );
      
      if (mounted) {
        setState(() {
          _mutuals = List<Map<String, dynamic>>.from(data);
        });
      }
    } catch (e) {
      debugPrint("Mutuals Fetch Error: $e");
    }
  }

  Future<void> _fetchGlobalSuggestions() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;
      final data = await supabase.from('profiles').select().neq('id', user.id).limit(10);
      if (mounted) {
        setState(() => _globalSuggestions = List<Map<String, dynamic>>.from(data));
      }
    } catch (e) {
      debugPrint("Global Suggestions Error: $e");
    }
  }

  Future<void> _toggleFollow(String targetUserId) async {
    final isCurrentlyFollowing = _followedIds.contains(targetUserId);
    if (isCurrentlyFollowing) {
      await _unfollowUser(targetUserId);
    } else {
      await _followUser(targetUserId);
    }
    _fetchMutuals();
  }

  Future<void> _followUser(String followingId) async {
    final user = supabase.auth.currentUser;
    if (user == null) return;
    setState(() => _followedIds.add(followingId));
    try {
      await supabase.from('followers').insert({'follower_id': user.id, 'following_id': followingId});
    } catch (e) {
      if (mounted) setState(() => _followedIds.remove(followingId));
    }
  }

  Future<void> _unfollowUser(String followingId) async {
    final user = supabase.auth.currentUser;
    if (user == null) return;
    setState(() => _followedIds.remove(followingId));
    try {
      await supabase.from('followers').delete().eq('follower_id', user.id).eq('following_id', followingId);
    } catch (e) {
      if (mounted) setState(() => _followedIds.add(followingId));
    }
  }

  // FIXED: Navigates to the selected user's profile
  void _navigateToProfile(String userId) {
    Navigator.push(
      context, 
      MaterialPageRoute(builder: (context) => UserProfileScreen(userId: userId))
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A1A),
      body: Column(
        children: [
          _buildSearchBar(),
          Expanded(child: _isSearching ? _buildSearchResults() : _buildDiscoveryView()),
        ],
      ),
    );
  }

  Widget _buildDiscoveryView() {
    return RefreshIndicator(
      onRefresh: _loadAllData,
      color: const Color(0xFFF39C12),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _buildSectionHeader("Mutual Connections"),
          _buildHorizontalMutuals(),
          const SizedBox(height: 25),
          _buildSectionHeader("Suggestions for you"),
          _buildVerticalSuggestions(),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildHorizontalMutuals() {
    return SizedBox(
      height: 200,
      child: _mutuals.isEmpty
          ? const Center(child: Text("No mutual connections", style: TextStyle(color: Colors.white24)))
          : ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              itemCount: _mutuals.length,
              itemBuilder: (context, index) => _buildUserCard(_mutuals[index]),
            ),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> user) {
    final String id = user['id']?.toString() ?? '';
    final bool isFollowing = _followedIds.contains(id);

    return Container(
      width: 150,
      margin: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: () => _navigateToProfile(id), // Link to profile
            child: CircleAvatar(
              radius: 35,
              backgroundImage: user['avatar_url'] != null ? NetworkImage(user['avatar_url']) : null,
              child: user['avatar_url'] == null ? const Icon(Icons.person, color: Colors.grey) : null,
            ),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () => _navigateToProfile(id), // Link to profile
            child: Text(
              user['full_name'] ?? 'User',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              // UPDATED: Use Yellow for Follow Back, Grey for Following
              backgroundColor: isFollowing ? Colors.white12 : const Color(0xFFF39C12),
              foregroundColor: isFollowing ? Colors.white : Colors.black,
              minimumSize: const Size(110, 30),
            ),
            onPressed: () => _toggleFollow(id),
            child: Text(isFollowing ? "Following" : "Follow Back", style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
          )
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      child: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
    );
  }
  
  Widget _buildVerticalSuggestions() {
    if (_globalSuggestions.isEmpty) return const SizedBox();
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _globalSuggestions.length,
      itemBuilder: (context, index) => _buildGlobalSuggestionTile(_globalSuggestions[index]),
    );
  }

  Widget _buildGlobalSuggestionTile(Map<String, dynamic> user) {
    final String id = user['id']?.toString() ?? '';
    final bool isFollowing = _followedIds.contains(id);
    return ListTile(
      onTap: () => _navigateToProfile(id), // Link to profile
      leading: CircleAvatar(
        backgroundImage: user['avatar_url'] != null ? NetworkImage(user['avatar_url']) : null,
        child: user['avatar_url'] == null ? const Icon(Icons.person, color: Colors.grey) : null,
      ),
      title: Text(user['full_name'] ?? 'User', style: const TextStyle(color: Colors.white)),
      trailing: OutlinedButton(
        style: OutlinedButton.styleFrom(
          // UPDATED: Yellow border/text for consistency
          side: BorderSide(color: isFollowing ? Colors.white24 : const Color(0xFFF39C12)),
          foregroundColor: isFollowing ? Colors.white60 : const Color(0xFFF39C12),
        ),
        onPressed: () => _toggleFollow(id),
        child: Text(isFollowing ? "Following" : "Follow"),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.all(15.0),
      child: TextField(
        controller: _searchController,
        onChanged: (val) => _handleSearch(val),
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: "Search people...",
          hintStyle: const TextStyle(color: Colors.white24),
          prefixIcon: const Icon(Icons.search, color: Color(0xFFF39C12)),
          filled: true,
          fillColor: const Color(0xFF2A2A2A),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Future<void> _handleSearch(String query) async {
    if (query.isEmpty) { 
      setState(() => _isSearching = false); 
      return; 
    }
    setState(() => _isSearching = true);
    final data = await supabase.from('profiles').select().ilike('full_name', '%$query%').limit(10);
    if (mounted) setState(() => _searchResults = List<Map<String, dynamic>>.from(data));
  }

  Widget _buildSearchResults() {
    return ListView.builder(
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        final user = _searchResults[index];
        return ListTile(
          leading: CircleAvatar(
            backgroundImage: user['avatar_url'] != null ? NetworkImage(user['avatar_url']) : null,
            child: user['avatar_url'] == null ? const Icon(Icons.person) : null,
          ),
          title: Text(user['full_name'] ?? '', style: const TextStyle(color: Colors.white)),
          subtitle: Text("@${user['username'] ?? ''}", style: const TextStyle(color: Colors.white24, fontSize: 12)),
          onTap: () => _navigateToProfile(user['id']), // Link to profile
        );
      },
    );
  }
}