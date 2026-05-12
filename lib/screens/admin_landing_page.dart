import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:animate_do/animate_do.dart';
import 'admin_dashboard.dart'; // Ensure karein ke aapka dashboard file name sahi ho

class AdminLandingPage extends StatefulWidget {
  const AdminLandingPage({super.key});

  @override
  State<AdminLandingPage> createState() => _AdminLandingPageState();
}

class _AdminLandingPageState extends State<AdminLandingPage> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passController = TextEditingController();
  bool _isLoading = false;

  // --- Login Logic & Navigation ---
  void _handleLogin() async {
    String email = _emailController.text.trim();
    String password = _passController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please enter both email and password"),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    // Mock Delay (Yahan aap Supabase/Firebase login logic daal sakte hain)
    await Future.delayed(const Duration(seconds: 1));

    setState(() => _isLoading = false);

    // Navigation to Dashboard
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const AdminDashboard()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final bool isWeb = size.width > 900;

    return Scaffold(
      body: Stack(
        children: [
          // 1. Theme Background
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1A2A44), Color(0xFF2D4B7D)],
              ),
            ),
          ),

          // 2. Main Layout (Split Screen for Web)
          Row(
            children: [
              // LEFT SIDE: Branding (Sirf Web View mein nazar ayega)
              if (isWeb)
                Expanded(
                  flex: 3,
                  child: FadeInLeft(
                    child: Container(
                      padding: const EdgeInsets.all(100),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _buildMiniTag("", Colors.cyanAccent),
                          const SizedBox(height: 20),
                          const Text(
                            'CITYFLOW\n360 ADMIN',
                            style: TextStyle(
                              fontSize: 80,
                              height: 0.9,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: -2,
                            ),
                          ),
                          const SizedBox(height: 25),
                          Text(
                            'Secure access to emergency networks, rescue operations\nand city-wide safety data management portal.',
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.white.withOpacity(0.5),
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // RIGHT SIDE: Login Panel
              Expanded(
                flex: 2,
                child: Container(
                  height: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.2),
                    border: Border(
                      left: BorderSide(color: Colors.white.withOpacity(0.05)),
                    ),
                  ),
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 50),
                      child: FadeInRight(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Mobile Logo (Sirf mobile view mein dikhega)
                            if (!isWeb) ...[
                              const Icon(Icons.admin_panel_settings, color: Colors.cyanAccent, size: 50),
                              const SizedBox(height: 20),
                            ],
                            
                            const Text(
                              "SIGN IN", 
                              style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              "Enter authorized credentials to proceed", 
                              style: TextStyle(color: Colors.white54, fontSize: 14)
                            ),
                            const SizedBox(height: 40),

                            // Input Fields
                            _buildTextField("Email Address", Icons.email_outlined, _emailController),
                            const SizedBox(height: 20),
                            _buildTextField("Password", Icons.lock_outline, _passController, isObscure: true),
                            
                            const SizedBox(height: 15),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () {},
                                child: const Text("Forgot Password?", style: TextStyle(color: Colors.cyanAccent, fontSize: 12)),
                              ),
                            ),

                            const SizedBox(height: 35),

                            // LOGIN BUTTON
                            MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: InkWell(
                                onTap: _isLoading ? null : _handleLogin,
                                child: Container(
                                  width: double.infinity,
                                  height: 60,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFF46B6CA), Color(0xFF4AB8D3)],
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF46B6CA).withOpacity(0.3),
                                        blurRadius: 20,
                                        offset: const Offset(0, 8),
                                      )
                                    ],
                                  ),
                                  child: _isLoading 
                                    ? const CircularProgressIndicator(color: Colors.white)
                                    : const Text(
                                        'AUTHENTICATE', 
                                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.5)
                                      ),
                                ),
                              ),
                            ),
                            
                            const SizedBox(height: 40),
                            const Center(
                              child: Text(
                                "SECURE AES-256 ENCRYPTED CONNECTION", 
                                style: TextStyle(color: Colors.white24, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1)
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- Helper Widgets ---

  Widget _buildTextField(String hint, IconData icon, TextEditingController controller, {bool isObscure = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(hint.toUpperCase(), style: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          obscureText: isObscure,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            prefixIcon: Icon(icon, color: Colors.cyanAccent, size: 20),
            filled: true,
            fillColor: Colors.white.withOpacity(0.05),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10), 
              borderSide: BorderSide(color: Colors.white.withOpacity(0.1))
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10), 
              borderSide: const BorderSide(color: Colors.cyanAccent, width: 1)
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMiniTag(String txt, Color col) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: col.withOpacity(0.1), 
        borderRadius: BorderRadius.circular(8), 
        border: Border.all(color: col.withOpacity(0.3))
      ),
      child: Text(
        txt, 
        style: TextStyle(color: col, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1)
      ),
    );
  }
}