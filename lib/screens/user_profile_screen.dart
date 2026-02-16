import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'post_detail_screen.dart';

class UserProfileScreen extends StatefulWidget {
  final String userId;

  const UserProfileScreen({super.key, required this.userId});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final supabase = Supabase.instance.client;
  Map<String, dynamic>? _userData;
  List<Map<String, dynamic>> _userPosts = [];
  bool _isLoading = true;
  bool _isFollowing = false;
  int _followerCount = 0;
  int _followingCount = 0;

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  Future<void> _loadProfileData() async {
      try {
        // 1. Fetch Profile Details
        final data = await supabase
            .from('profiles')
            .select()
            .eq('id', widget.userId)
            .maybeSingle();

        // 2. Check if current user is already following
        final currentUser = supabase.auth.currentUser;
        bool followingStatus = false;
        if (currentUser != null && currentUser.id != widget.userId) {
          final followDoc = await supabase
              .from('followers')
              .select()
              .eq('follower_id', currentUser.id)
              .eq('following_id', widget.userId)
              .maybeSingle();
          followingStatus = followDoc != null;
        }

        // 3. FETCH COUNTS (Modern Syntax)
        // Note: In newer Supabase versions, .count() returns a PostgrestResponse 
        // where the count is accessible directly.
        final followersRes = await supabase
            .from('followers')
            .select('*') // Only one argument here
            .eq('following_id', widget.userId)
            .count(CountOption.exact); // Chain count here

        final followingRes = await supabase
            .from('followers')
            .select('*')
            .eq('follower_id', widget.userId)
            .count(CountOption.exact);
        // 4. Fetch Posts
        final postsData = await supabase
            .from('posts')
            .select()
            .eq('user_id', widget.userId)
            .order('created_at', ascending: false);

        if (mounted) {
          setState(() {
            _userData = data;
            _isFollowing = followingStatus;
            
            // FIX: Use '?? []' to handle cases where user has zero posts
            _userPosts = List<Map<String, dynamic>>.from(postsData);
            
            // FIX: Access the .count property from the response
            _followerCount = followersRes.count;
            _followingCount = followingRes.count;
          });
        }
      } catch (e) {
        debugPrint("Profile Load Error: $e");
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }

  Future<void> _toggleFollow() async {
    final currentUser = supabase.auth.currentUser;
    if (currentUser == null) return;
    
    // FIX 2: Store current state to rollback if DB call fails
    final wasFollowing = _isFollowing;
    
    setState(() {
      _isFollowing = !_isFollowing;
      _followerCount = _isFollowing ? _followerCount + 1 : _followerCount - 1;
    });

    try {
      if (wasFollowing) {
        await supabase.from('followers').delete().match({
          'follower_id': currentUser.id,
          'following_id': widget.userId,
        });
      } else {
        await supabase.from('followers').insert({
          'follower_id': currentUser.id,
          'following_id': widget.userId,
        });
      }
    } catch (e) {
      // Rollback UI if database update fails
      if (mounted) {
        setState(() {
          _isFollowing = wasFollowing;
          _followerCount = wasFollowing ? _followerCount + 1 : _followerCount - 1;
        });
      }
      debugPrint("Toggle Follow Error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFF1A1A1A),
        body: Center(child: CircularProgressIndicator(color: Color(0xFFF39C12))),
      );
    }

    // FIX 3: Safety check for missing user data
    if (_userData == null) {
      return Scaffold(
        backgroundColor: const Color(0xFF1A1A1A),
        appBar: AppBar(backgroundColor: Colors.transparent),
        body: const Center(child: Text("User not found", style: TextStyle(color: Colors.white))),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF1A1A1A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(_userData?['username'] ?? 'Profile',
            style: const TextStyle(color: Colors.white)),
      ),
      body: RefreshIndicator(
        onRefresh: _loadProfileData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            children: [
              const SizedBox(height: 20),
              CircleAvatar(
                radius: 50,
                backgroundColor: const Color(0xFF2A2A2A),
                backgroundImage: _userData?['avatar_url'] != null
                    ? NetworkImage(_userData!['avatar_url'])
                    : null,
                child: _userData?['avatar_url'] == null
                    ? const Icon(Icons.person, size: 50, color: Colors.white24)
                    : null,
              ),
              const SizedBox(height: 15),
              Text(_userData?['full_name'] ?? 'User Name',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold)),
              Text("@${_userData?['username'] ?? 'unknown'}",
                  style: const TextStyle(color: Color(0xFFF39C12), fontSize: 14)),
              
              const SizedBox(height: 25),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildStatColumn("Posts", _userPosts.length.toString()),
                  _buildStatDivider(),
                  _buildStatColumn("Followers", _followerCount.toString()),
                  _buildStatDivider(),
                  _buildStatColumn("Following", _followingCount.toString()),
                ],
              ),

              const SizedBox(height: 25),

              if (supabase.auth.currentUser?.id != widget.userId)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _toggleFollow,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _isFollowing
                            ? Colors.transparent
                            : const Color(0xFFF39C12),
                        foregroundColor: _isFollowing ? Colors.white : Colors.black,
                        side: _isFollowing
                            ? const BorderSide(color: Colors.white24)
                            : null,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      child: Text(_isFollowing ? "Following" : "Follow"),
                    ),
                  ),
                ),

              const SizedBox(height: 30),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("About",
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16)),
                      const SizedBox(height: 8),
                      Text(_userData?['bio'] ?? "No bio added.",
                          style:
                              const TextStyle(color: Colors.white70, height: 1.5)),
                    ],
                  ),
                ),
              ),

              const Divider(color: Colors.white10, height: 40),

              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text("Posts & Activity",
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16)),
                ),
              ),

              if (_userPosts.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 50),
                  child: Text("This user has no posts yet.",
                      style: TextStyle(color: Colors.white24)),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(2),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 2,
                    mainAxisSpacing: 2,
                  ),
                  itemCount: _userPosts.length,
                  itemBuilder: (context, index) {
                    final post = _userPosts[index];
                    return GestureDetector(
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => PostDetailScreen(post: post),
                          ),
                        );
                        // Refresh after coming back in case the post was changed
                        _loadProfileData(); 
                      },
                      child: Container(
                        color: const Color(0xFF2A2A2A), // Matches your ProfileTab background
                        child: post['image_url'] != null 
                          ? Image.network(
                              post['image_url'],
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  const Icon(Icons.broken_image, color: Colors.white24),
                            )
                          : Center(
                              child: Padding(
                                padding: const EdgeInsets.all(8.0),
                                child: Text(
                                  post['content'] ?? post['caption'] ?? "",
                                  style: const TextStyle(color: Colors.white, fontSize: 10),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 4,
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatColumn(String label, String value) {
    return Column(
      children: [
        Text(value,
            style: const TextStyle(
                color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12)),
      ],
    );
  }

  Widget _buildStatDivider() {
    return Container(
      height: 20,
      width: 1,
      color: Colors.white10,
      margin: const EdgeInsets.symmetric(horizontal: 20),
    );
  }
}