import 'dart:io';
import 'package:flutter/foundation.dart'; // For kIsWeb
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'edit_profile_screen.dart';
import 'post_detail_screen.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  final supabase = Supabase.instance.client;
  final TextEditingController _postController = TextEditingController();
  
  Map<String, dynamic>? _profile;
  List<Map<String, dynamic>> _posts = [];
  
  int _followerCount = 0;
  int _followingCount = 0;
  bool _isPosting = false;
  XFile? _pickedImage;

  // Track the loading state via a Future
  Future<void>? _profileLoadFuture;

  @override
  void initState() {
    super.initState();
    _profileLoadFuture = _fetchProfileAndPosts();
  }

  Future<void> _fetchProfileAndPosts() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;
      final userId = user.id;

      // Use Future.wait to fetch everything in one network request
      final results = await Future.wait([
        // index 0: Profile Details
        supabase.from('profiles').select().eq('id', userId).maybeSingle(),
        
        // index 1: User Posts
        supabase.from('posts').select().eq('user_id', userId).order('created_at', ascending: false),
        
        // index 2: Followers (Simple select to avoid syntax errors)
        supabase.from('followers').select('id').eq('following_id', userId),
            
        // index 3: Following (Simple select to avoid syntax errors)
        supabase.from('followers').select('id').eq('follower_id', userId),
      ]);

      if (mounted) {
        setState(() {
          _profile = results[0] as Map<String, dynamic>?;
          _posts = List<Map<String, dynamic>>.from(results[1] as List);
          
          // We manually count the length of the returned lists
          final followersData = results[2] as List;
          final followingData = results[3] as List;
          
          _followerCount = followersData.length;
          _followingCount = followingData.length;
        });
      }
    } catch (e) {
      debugPrint("Fetch Error: $e");
      rethrow; 
    }
  }

  Future<void> _onRefresh() async {
    setState(() {
      _profileLoadFuture = _fetchProfileAndPosts();
    });
    await _profileLoadFuture;
  }

  Future<void> _handleCreatePost() async {
    if (_postController.text.trim().isEmpty && _pickedImage == null) return;

    setState(() => _isPosting = true);
    try {
      final userId = supabase.auth.currentUser!.id;
      String? imageUrl;

      if (_pickedImage != null) {
        final fileBytes = await _pickedImage!.readAsBytes();
        final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
        final path = 'posts/$userId/$fileName';

        await supabase.storage.from('avatars').uploadBinary(path, fileBytes);
        imageUrl = supabase.storage.from('avatars').getPublicUrl(path);
      }

      await supabase.from('posts').insert({
        'user_id': userId,
        'content': _postController.text.trim(),
        'image_url': imageUrl,
      });

      _postController.clear();
      setState(() => _pickedImage = null);
      if (mounted) Navigator.pop(context);
      
      _onRefresh(); 
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Post Error: $e")));
    } finally {
      if (mounted) setState(() => _isPosting = false);
    }
  }

  void _showCreatePostSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF2A2A2A),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 20, right: 20, top: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("New Post", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 15),
              TextField(
                controller: _postController,
                maxLines: 3,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  hintText: "What's happening?",
                  hintStyle: TextStyle(color: Colors.white24),
                  border: InputBorder.none,
                ),
              ),
              if (_pickedImage != null)
                Container(
                  height: 150,
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: kIsWeb ? Image.network(_pickedImage!.path) : Image.file(File(_pickedImage!.path)),
                  ),
                ),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.photo_library_outlined, color: Color(0xFFF39C12)),
                    onPressed: () async {
                      final img = await ImagePicker().pickImage(source: ImageSource.gallery);
                      if (img != null) setSheetState(() => _pickedImage = img);
                    },
                  ),
                  const Spacer(),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFF39C12)),
                    onPressed: _isPosting ? null : _handleCreatePost,
                    child: _isPosting 
                      ? const SizedBox(height: 15, width: 15, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                      : const Text("Post", style: TextStyle(color: Colors.black)),
                  ),
                ],
              ),
              const SizedBox(height: 15),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FutureBuilder(
        future: _profileLoadFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Color(0xFFF39C12)),
                  SizedBox(height: 20),
                  Text("Loading profile...", style: TextStyle(color: Colors.white54)),
                ],
              ),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 40),
                  const SizedBox(height: 10),
                  Text("Error loading data", style: const TextStyle(color: Colors.white70)),
                  TextButton(onPressed: _onRefresh, child: const Text("Retry", style: TextStyle(color: Color(0xFFF39C12)))),
                ],
              ),
            );
          }

          return Stack(
            children: [
              RefreshIndicator(
                color: const Color(0xFFF39C12),
                onRefresh: _onRefresh,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: Column(
                    children: [
                      _buildHeader(),
                      _buildStats(),
                      const Divider(color: Colors.white10, thickness: 1),
                      _buildPostGrid(),
                    ],
                  ),
                ),
              ),
              Positioned(
                bottom: 20,
                right: 20,
                child: FloatingActionButton(
                  backgroundColor: const Color(0xFFF39C12),
                  child: const Icon(Icons.add, color: Colors.black),
                  onPressed: _showCreatePostSheet,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
      child: Column(
        children: [
          CircleAvatar(
            radius: 60,
            backgroundColor: const Color(0xFF333333),
            backgroundImage: _profile?['avatar_url'] != null ? NetworkImage(_profile!['avatar_url']) : null,
            child: _profile?['avatar_url'] == null 
                ? const Icon(Icons.person, size: 60, color: Colors.grey) : null,
          ),
          const SizedBox(height: 15),
          Text(_profile?['full_name'] ?? 'User Name', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
          Text("@${_profile?['username'] ?? 'username'}", style: const TextStyle(color: Color(0xFFF39C12), fontSize: 16)),
          const SizedBox(height: 10),
          Text(_profile?['bio'] ?? 'No bio yet...', style: const TextStyle(color: Colors.grey, fontSize: 14)),
          const SizedBox(height: 15),
          OutlinedButton(
            style: OutlinedButton.styleFrom(side: const BorderSide(color: Color(0xFFF39C12))),
            onPressed: () async {
              if (_profile == null) return;
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => EditProfileScreen(profile: _profile!)),
              );
              _onRefresh(); 
            },
            child: const Text("Edit Profile", style: TextStyle(color: Color(0xFFF39C12))),
          ),
        ],
      ),
    );
  }

  Widget _buildStats() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _statItem("Posts", _posts.length.toString()),
          _statItem("Followers", _followerCount.toString()),
          _statItem("Following", _followingCount.toString()),
        ],
      ),
    );
  }

  Widget _statItem(String label, String count) {
    return Column(
      children: [
        Text(count, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13)),
      ],
    );
  }

  Widget _buildPostGrid() {
    if (_posts.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 100),
        child: Text("No posts yet", style: TextStyle(color: Colors.white24, fontSize: 16)),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3, crossAxisSpacing: 2, mainAxisSpacing: 2,
      ),
      itemCount: _posts.length,
      itemBuilder: (context, index) {
        final post = _posts[index];
        return InkWell(
          onTap: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => PostDetailScreen(post: post)),
            );
            _onRefresh();
          },
          child: Container(
            color: const Color(0xFF2A2A2A),
            child: post['image_url'] != null
                ? Image.network(post['image_url'], fit: BoxFit.cover)
                : Center(
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Text(
                        post['content'] ?? "",
                        style: const TextStyle(color: Colors.white, fontSize: 10),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 4,
                      ),
                    ),
                  ),
          ),
        );
      },
    );
  }
}