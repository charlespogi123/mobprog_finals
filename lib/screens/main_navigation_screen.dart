import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'profile_screen.dart';
import 'network_screen.dart';

class MainNavigationScreen extends StatelessWidget {
  const MainNavigationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: 2,
      child: Scaffold(
        // Grey background for the whole app
        backgroundColor: const Color(0xFF222222),
        appBar: AppBar(
          backgroundColor: const Color(0xFF2A2A2A),
          elevation: 0,
          title: const Text(
            'CHARLES APP',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
            ),
          ),
          // --- LOGOUT BUTTON ADDED HERE ---
          actions: [
            IconButton(
              icon: const Icon(Icons.logout_rounded, color: Color(0xFFF39C12)),
              tooltip: 'Logout',
              onPressed: () async {
                await Supabase.instance.client.auth.signOut();
                if (context.mounted) {
                  // Assuming your login route is named '/' or '/login'
                  Navigator.pushReplacementNamed(context, '/');
                }
              },
            ),
          ],
          bottom: const TabBar(
            // Yellow indicator and selected icon color
            indicatorColor: Color(0xFFF39C12),
            labelColor: Color(0xFFF39C12),
            unselectedLabelColor: Colors.grey,
            indicatorWeight: 3,
            tabs: [
              Tab(icon: Icon(Icons.language), text: 'Network'),
              Tab(icon: Icon(Icons.person), text: 'Profile'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            NetworkTab(),
            ProfileTab(), // Your stateful profile logic
          ],
        ),
      ),
    );
  }
}