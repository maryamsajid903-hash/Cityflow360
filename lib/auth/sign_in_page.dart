import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:animate_do/animate_do.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/supabase_service.dart';
import '../widgets/glass_box.dart';
import '../screens/admin_dashboard.dart';
import 'reset_password_page.dart';

class SignInPage extends StatefulWidget {
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      setState(() => _errorMessage = 'Please fill in all fields');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 1. Supabase se normal sign in karein
      final response = await SupabaseService.signIn(
        _emailController.text.trim(),
        _passwordController.text.trim(),
      );

      final user = response.user;

      if (user != null) {
        // 2. Role Check Karein (App Metadata se)
        // Hum check kar rahe hain ke user ke metadata mein role 'admin' hai ya nahi
        final String? role = user.appMetadata['role'];

        if (role == 'admin') {
          // SUCCESS: Admin hai, dashboard par bhejo
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const AdminDashboard()),
            );
          }
        } else {
          // FAILURE: Admin nahi hai, dhoke se login hua hai
          // Is liye foran Sign Out karo aur error dikhao
          await Supabase.instance.client.auth.signOut();
          setState(() {
            _errorMessage = "Access Denied: You don't have Admin privileges.";
          });
        }
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().contains('Invalid login credentials') 
            ? 'Invalid email or password' 
            : e.toString().replaceAll('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      body: Stack(
        children: [
          // Background Gradient
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF667eea), Color(0xFF764ba2), Color(0xFF6B8DD6)],
              ),
            ),
          ),

          // Main Content
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 30),
                child: Column(
                  children: [
                    // Logo Section
                    FadeInDown(
                      child: GlassBox(
                        radius: 80,
                        child: Container(
                          height: 100, width: 100,
                          alignment: Alignment.center,
                          child: const Icon(Icons.admin_panel_settings_rounded, size: 50, color: Colors.white),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    FadeInUp(
                      child: const Text(
                        'Admin Secure Login',
                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                    const SizedBox(height: 40),

                    // Email Field
                    _buildInputField(_emailController, 'Admin Email', Icons.email, false),
                    const SizedBox(height: 20),

                    // Password Field
                    _buildInputField(_passwordController, 'Password', Icons.lock, true),
                    
                    const SizedBox(height: 20),

                    // Error Message
                    if (_errorMessage != null)
                      FadeIn(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(color: Colors.yellowAccent, fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                      ),

                    const SizedBox(height: 30),

                    // Login Button
                    FadeInUp(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 60),
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF764ba2),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                        ),
                        onPressed: _isLoading ? null : _signIn,
                        child: _isLoading 
                          ? const CircularProgressIndicator() 
                          : const Text('ENTER DASHBOARD', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField(TextEditingController controller, String hint, IconData icon, bool isPassword) {
    return FadeInUp(
      child: GlassBox(
        radius: 15,
        child: TextField(
          controller: controller,
          obscureText: isPassword,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.white.withOpacity(0.7)),
            prefixIcon: Icon(icon, color: Colors.white),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          ),
        ),
      ),
    );
  }
}