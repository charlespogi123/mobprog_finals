import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main_navigation_screen.dart';
import 'setup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool isLogin = true;
  bool _isProcessing = false; // Added loading state for button

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: const Text('Authentication Error', style: TextStyle(color: Colors.white)),
        content: Text(message, style: const TextStyle(color: Colors.grey)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK', style: TextStyle(color: Color(0xFFF39C12))),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF222222),
      appBar: AppBar(
        // NEW: Grey and White Header Style
        backgroundColor: const Color(0xFF2A2A2A),
        elevation: 0,
        title: Text(
          isLogin ? 'LOGIN' : 'SIGN UP', 
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.5)
        ),
        centerTitle: true,
      ),
      body: Center(
        child: SingleChildScrollView(
          child: Container(
            width: 400,
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.all(30),
            decoration: BoxDecoration(
              color: const Color(0xFF2A2A2A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('CHARLES APP', style: TextStyle(color: Colors.white, letterSpacing: 3, fontSize: 18)),
                  const SizedBox(height: 30),
                  TextFormField(
                    controller: emailController,
                    style: const TextStyle(color: Colors.white),
                    decoration: _inputDecoration('Email'),
                    validator: (val) => (val == null || !val.contains('@')) ? 'Invalid email' : null,
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: passwordController,
                    obscureText: _obscurePassword,
                    style: const TextStyle(color: Colors.white),
                    decoration: _inputDecoration('Password', suffixIcon: IconButton(
                      icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility, color: Colors.grey),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    )),
                    validator: (val) => (val == null || val.length < 6) ? 'Min 6 characters' : null,
                  ),
                  if (!isLogin) ...[
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: confirmPasswordController,
                      obscureText: _obscureConfirmPassword,
                      style: const TextStyle(color: Colors.white),
                      decoration: _inputDecoration('Confirm Password'),
                      validator: (val) => val != passwordController.text ? 'Passwords match fail' : null,
                    ),
                  ],
                  const SizedBox(height: 30),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF39C12), 
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: _isProcessing ? null : () {
                        if (_formKey.currentState!.validate()) _showConfirmDialog();
                      },
                      child: _isProcessing 
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                        : Text(isLogin ? 'LOGIN' : 'SIGN UP', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() { isLogin = !isLogin; _formKey.currentState?.reset(); }),
                    child: Text(isLogin ? "Need an account? Sign Up" : "Have an account? Login", style: const TextStyle(color: Colors.grey)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
    
  InputDecoration _inputDecoration(String label, {Widget? suffixIcon}) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.grey),
      suffixIcon: suffixIcon,
      enabledBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.grey)),
      focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Color(0xFFF39C12))), // Focus remains Orange
    );
  }

  void _showConfirmDialog() {
    showDialog(
      context: context,
      barrierDismissible: false, // Prevent closing during auth
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: const Text('Confirm', style: TextStyle(color: Colors.white)),
        content: Text(isLogin ? 'Login now?' : 'Create account?', style: const TextStyle(color: Colors.grey)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFF39C12)),
            onPressed: () async {
              Navigator.pop(context); // Close dialog
              setState(() => _isProcessing = true); // Start loading
              
              final supabase = Supabase.instance.client;
              try {
                if (isLogin) {
                  await supabase.auth.signInWithPassword(
                    email: emailController.text.trim(),
                    password: passwordController.text.trim(),
                  );
                } else {
                  await supabase.auth.signUp(
                    email: emailController.text.trim(),
                    password: passwordController.text.trim(),
                  );
                }

                if (mounted) {
                  final user = supabase.auth.currentUser;
                  if (user == null) {
                    setState(() => _isProcessing = false);
                    return;
                  }

                  // 1. Wait for DB Trigger (Crucial to prevent RangeError on next screen)
                  await Future.delayed(const Duration(milliseconds: 800));

                  final profileData = await supabase
                      .from('profiles')
                      .select('username')
                      .eq('id', user.id)
                      .maybeSingle();

                  if (mounted) {
                    final hasUsername = profileData != null && 
                                        profileData['username'] != null && 
                                        profileData['username'].toString().trim().isNotEmpty;

                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (context) => hasUsername ? const MainNavigationScreen() : const SetupScreen(),
                      ),
                    );
                  }
                }
              } on AuthException catch (e) {
                if (mounted) {
                  setState(() => _isProcessing = false);
                  _showErrorDialog(e.message);
                }
              } catch (e) {
                if (mounted) {
                  setState(() => _isProcessing = false);
                  _showErrorDialog("An unexpected error occurred.");
                }
              }
            },
            child: const Text('Confirm', style: TextStyle(color: Colors.black)),
          ),
        ],
      ),
    );
  }
}