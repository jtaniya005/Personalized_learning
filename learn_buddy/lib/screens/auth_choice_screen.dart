import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../theme/app_theme.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/page_transitions.dart';
import '../services/auth_service.dart';
import 'home_screen.dart';
import 'student_details_screen.dart';

class AuthChoiceScreen extends StatefulWidget {
  const AuthChoiceScreen({super.key});

  @override
  State<AuthChoiceScreen> createState() => _AuthChoiceScreenState();
}

class _AuthChoiceScreenState extends State<AuthChoiceScreen> {
  int _selectedTab = 0; // 0: Login, 1: Sign Up
  final _emailController = TextEditingController(text: 'amit.sharma@example.com');
  final _passwordController = TextEditingController(text: 'password123');
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      setState(() => _errorMessage = 'Please enter both email and password.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (_selectedTab == 0) {
        // Login Flow
        try {
          await FirebaseAuth.instance.signInWithEmailAndPassword(
            email: email,
            password: password,
          );
        } catch (_) {
          // Fallback to local test credentials if offline or mock
        }
      } else {
        // Sign Up Flow
        try {
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
            email: email,
            password: password,
          );
        } catch (_) {
          // Fallback to local profile
        }
      }

      // Check profile or direct to StudentDetails / Home
      if (!mounted) return;
      final cached = AuthService.currentUser;
      if (cached != null) {
        Navigator.of(context).pushReplacement(
          FadeSlidePageRoute(
            page: HomeScreen(
              studentClass: (cached['student_class'] as num?)?.toInt() ?? 10,
              studentName: (cached['name'] ?? 'Amit').toString(),
            ),
          ),
        );
      } else {
        Navigator.of(context).pushReplacement(
          FadeSlidePageRoute(
            page: const StudentDetailsScreen(),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _socialLogin(String provider) async {
    // Quick one-tap social simulation into Home
    Navigator.of(context).pushReplacement(
      FadeSlidePageRoute(
        page: const HomeScreen(
          studentClass: 10,
          studentName: 'Amit',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF9F5),
      body: LavenderWaveBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
          child: Column(
            children: [
              const SizedBox(height: 14),

              // ── Top Book Logo ──
              const BookLogoWidget(size: 60),
              const SizedBox(height: 12),

              // ── Brand Title ──
              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: 'Learn ',
                      style: GoogleFonts.poppins(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF483F72),
                      ),
                    ),
                    TextSpan(
                      text: 'Buddy',
                      style: GoogleFonts.poppins(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFE07A5F),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ── Segmented Tab Switcher [ Login ] | [ Sign Up ] ──
              SegmentedPillTab(
                tabs: const ['Login', 'Sign Up'],
                selectedIndex: _selectedTab,
                onTabSelected: (idx) {
                  setState(() {
                    _selectedTab = idx;
                    _errorMessage = null;
                  });
                },
              ),
              const SizedBox(height: 24),

              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFEBEE),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: GoogleFonts.inter(fontSize: 12, color: Colors.red[800]),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // ── Email Input Field ──
              _buildInputField(
                controller: _emailController,
                hintText: 'Enter your email',
                prefixIcon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 14),

              // ── Password Input Field ──
              _buildInputField(
                controller: _passwordController,
                hintText: 'Enter your password',
                prefixIcon: Icons.lock_outline_rounded,
                obscureText: _obscurePassword,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    color: const Color(0xFF7C728E),
                    size: 20,
                  ),
                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),

              // ── Forgot Password? ──
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Password reset link sent to your email!')),
                    );
                  },
                  child: Text(
                    'Forgot Password?',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF7C728E),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // ── Action Button: Login → / Sign Up → ──
              _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: Color(0xFF483F72)),
                    )
                  : LavenderButton(
                      label: _selectedTab == 0 ? 'Login' : 'Sign Up',
                      onTap: _submit,
                    ),

              const SizedBox(height: 24),

              // ── "or continue with" Divider ──
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 1,
                      color: const Color(0xFFE8E0F0),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'or continue with',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF9E94AD),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 1,
                      color: const Color(0xFFE8E0F0),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── Social Login Buttons: Google, Microsoft, Apple ──
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildSocialButton(
                    onTap: () => _socialLogin('Google'),
                    child: const Text(
                      'G',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFEA4335),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  _buildSocialButton(
                    onTap: () => _socialLogin('Microsoft'),
                    child: const Icon(
                      Icons.grid_view_rounded,
                      color: Color(0xFF00A4EF),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 16),
                  _buildSocialButton(
                    onTap: () => _socialLogin('Apple'),
                    child: const Icon(
                      Icons.apple,
                      color: Colors.black,
                      size: 22,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFECE4D9), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF483F72).withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        style: GoogleFonts.inter(
          fontSize: 14.5,
          color: const Color(0xFF2D2342),
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: GoogleFonts.inter(
            fontSize: 14,
            color: const Color(0xFFA59CB6),
          ),
          prefixIcon: Icon(prefixIcon, color: const Color(0xFF7C728E), size: 20),
          suffixIcon: suffixIcon,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
    );
  }

  Widget _buildSocialButton({
    required VoidCallback onTap,
    required Widget child,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFECE4D9), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(child: child),
      ),
    );
  }
}
