import 'dart:io';
import 'package:flutter/foundation.dart'; 
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class EditProfileScreen extends StatefulWidget {
  final Map<String, dynamic> profile;
  const EditProfileScreen({super.key, required this.profile});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final supabase = Supabase.instance.client;
  late TextEditingController _usernameController;
  late TextEditingController _bioController;
  bool _isSaving = false;
  XFile? _newAvatar;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(text: widget.profile['username']);
    _bioController = TextEditingController(text: widget.profile['bio']);
  }

  Future<void> _saveProfile() async {
    final newUsername = _usernameController.text.trim();
    final oldUsername = widget.profile['username'];
    final lastChangedStr = widget.profile['username_last_changed'];
    
    // --- 7-DAY COOLDOWN LOGIC ---
    if (newUsername != oldUsername && lastChangedStr != null) {
      final lastChanged = DateTime.parse(lastChangedStr);
      final difference = DateTime.now().difference(lastChanged).inDays;
      
      if (difference < 7) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("You can change your username again in ${7 - difference} days."))
        );
        return;
      }
    }

    setState(() => _isSaving = true);

    try {
      final userId = supabase.auth.currentUser!.id;
      String? avatarUrl = widget.profile['avatar_url'];

      if (_newAvatar != null) {
        final bytes = await _newAvatar!.readAsBytes();
        final path = 'avatars/$userId/profile.jpg';
        await supabase.storage.from('avatars').uploadBinary(path, bytes, fileOptions: const FileOptions(upsert: true));
        avatarUrl = supabase.storage.from('avatars').getPublicUrl(path);
      }

      final updates = {
        'username': newUsername,
        'bio': _bioController.text.trim(),
        'avatar_url': avatarUrl,
      };

      if (newUsername != oldUsername) {
        updates['username_last_changed'] = DateTime.now().toIso8601String();
      }

      await supabase.from('profiles').update(updates).eq('id', userId);

      if (mounted) Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A1A), // Darker background for better contrast
      appBar: AppBar(
        title: const Text("Edit Profile", style: TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF2A2A2A),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white), // Makes back arrow white
        actions: [
          IconButton(
            // Changed save icon from orange to white/grey
            icon: _isSaving 
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) 
                : const Icon(Icons.check, color: Colors.white),
            onPressed: _isSaving ? null : _saveProfile,
          )
        ],
      ),
      body: SingleChildScrollView( // Added scroll to prevent overflow when keyboard is open
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 20),
            GestureDetector(
              onTap: () async {
                final img = await ImagePicker().pickImage(source: ImageSource.gallery);
                if (img != null) setState(() => _newAvatar = img);
              },
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircleAvatar(
                    radius: 60,
                    backgroundColor: const Color(0xFF333333),
                    backgroundImage: _newAvatar != null 
                        ? (kIsWeb ? NetworkImage(_newAvatar!.path) : FileImage(File(_newAvatar!.path)) as ImageProvider)
                        : (widget.profile['avatar_url'] != null ? NetworkImage(widget.profile['avatar_url']) : null),
                    child: widget.profile['avatar_url'] == null && _newAvatar == null
                        ? const Icon(Icons.person, size: 60, color: Colors.white24)
                        : null,
                  ),
                  // Dark overlay to make the camera icon stand out
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.3),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.camera_alt, color: Colors.white70, size: 30),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
            
            // Username field with Grey/White theme
            TextField(
              controller: _usernameController,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: "Username",
                labelStyle: TextStyle(color: Colors.white70), // Grey label
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
                focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white)), // White highlight
              ),
            ),
            
            const SizedBox(height: 20),
            
            // Bio field with Grey/White theme
            TextField(
              controller: _bioController,
              style: const TextStyle(color: Colors.white),
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: "Bio",
                labelStyle: TextStyle(color: Colors.white70), // Grey label
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
                focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white)), // White highlight
              ),
            ),
          ],
        ),
      ),
    );
  }
}