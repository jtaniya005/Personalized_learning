import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';
import '../widgets/cyberpunk_decorations.dart';
import '../widgets/page_transitions.dart';
import 'home_screen.dart';
import 'register_screen.dart';
import 'student_details_screen.dart';
import '../services/auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool obscure = true;
  bool isLoading = false;
  bool rememberMe = true;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> _loginWithEmail() async {
    final email = emailController.text.trim();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF1E243D),
          content: Text('Please enter email and password', style: TextStyle(color: Colors.white)),
        ),
      );
      return;
    }

    setState(() => isLoading = true);

    // 1. First attempt Backend Direct Login (Local DB / JWT)
    final backendRes = await AuthService.login(email: email, password: password);
    if (backendRes['success'] == true) {
      if (mounted) {
        setState(() => isLoading = false);
        final user = backendRes['user'] as Map<String, dynamic>;
        _routeAfterLogin(user);
      }
      return;
    }

    // 2. Fallback to Firebase Auth
    try {
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (mounted) {
        setState(() => isLoading = false);
        final profile = await AuthService.getProfile();
        _routeAfterLogin(profile ?? {'email': email, 'name': cred.user?.displayName ?? 'Student'});
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        setState(() => isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF1E243D),
            content: Text(
              backendRes['message'] ?? e.message ?? 'Login failed',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF1E243D),
            content: Text(
              backendRes['message'] ?? 'Error: ${e.toString()}',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        );
      }
    }
  }

  void _routeAfterLogin(Map<String, dynamic> user) async {
    final marksheetData = user['marksheet_data'] as Map?;
    final hasCompletedMarksheet = marksheetData != null && marksheetData.isNotEmpty;
    final hasSchool = user['school'] != null && user['school'].toString().trim().isNotEmpty;
    final hasSubjects = user['subjects'] != null && (user['subjects'] as List).isNotEmpty;

    final prefs = await SharedPreferences.getInstance();
    final hasLocalOnboarding = prefs.getBool('has_completed_onboarding') ?? false;

    if (hasCompletedMarksheet || hasSchool || hasSubjects || hasLocalOnboarding) {
      await prefs.setBool('has_completed_onboarding', true);
      if (!mounted) return;
      // Direct to Dashboard
      Navigator.of(context).pushReplacement(
        FadeSlidePageRoute(
          page: HomeScreen(
            studentClass: user['student_class'] as int? ?? 10,
            studentName: user['name'] ?? 'Student',
            avatarIndex: user['avatar_index'] as int? ?? 0,
          ),
        ),
      );
    } else {
      if (!mounted) return;
      // Step 2 & 3: Details & Marksheet Screen
      Navigator.of(context).pushReplacement(
        FadeSlidePageRoute(
          page: StudentDetailsScreen(initialUser: user),
        ),
      );
    }
  }

  Future<void> _loginWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) return;
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final cred = await FirebaseAuth.instance.signInWithCredential(credential);
      if (mounted) {
        final profile = await AuthService.getProfile();
        _routeAfterLogin(profile ?? {'email': cred.user?.email, 'name': cred.user?.displayName ?? 'Student'});
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF1E243D),
            content: Text('Google Sign-In failed: ${e.toString()}', style: const TextStyle(color: Colors.white)),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CyberpunkColors.bgDark,
      body: CyberpunkBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Top Bar: Back Button ──
                FrostedGlassButton(
                  size: 42,
                  borderRadius: 21,
                  onTap: () => Navigator.of(context).pop(),
                  child: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 28),

                // ── Title: Welcome Back! ──
                Text(
                  'Welcome Back!',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 6),

                // ── Subtitle ──
                Text(
                  'Continue your learning journey\nwith Learn Buddy',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFFA5B4FC).withOpacity(0.85),
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 32),

                // ── Input 1: Email ──
                _buildGlassInputField(
                  controller: emailController,
                  hint: 'Email or Student ID',
                  icon: Icons.mail_outline_rounded,
                  iconColor: CyberpunkColors.neonCyan,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _loginWithEmail(),
                ),
                const SizedBox(height: 16),

                // ── Input 2: Password ──
                _buildGlassInputField(
                  controller: passwordController,
                  hint: 'Password',
                  icon: Icons.lock_outline_rounded,
                  iconColor: CyberpunkColors.neonPurple,
                  isPassword: true,
                  obscure: obscure,
                  textInputAction: TextInputAction.done,
                  onToggleObscure: () => setState(() => obscure = !obscure),
                  onSubmitted: (_) => _loginWithEmail(),
                ),
                const SizedBox(height: 16),

                // ── Remember me & Forgot Password Row ──
                Row(
                  children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: Checkbox(
                        value: rememberMe,
                        activeColor: CyberpunkColors.neonCyan,
                        checkColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                        side: BorderSide(color: Colors.white.withOpacity(0.35), width: 1.4),
                        onChanged: (v) => setState(() => rememberMe = v ?? true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Remember me',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: CyberpunkColors.textMuted,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: Color(0xFF1E243D),
                            content: Text(
                              'Please contact support or sign in with Google.',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                        );
                      },
                      style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero),
                      child: Text(
                        'Forgot Password?',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: CyberpunkColors.neonCyan,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),

                // ── Primary Button: Log In ➔ ──
                GestureDetector(
                  onTap: isLoading ? null : _loginWithEmail,
                  child: Container(
                    width: double.infinity,
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [CyberpunkColors.neonCyan, CyberpunkColors.neonPurple],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: CyberpunkColors.neonCyan.withOpacity(0.35),
                          blurRadius: 14,
                          offset: const Offset(-2, 3),
                        ),
                        BoxShadow(
                          color: CyberpunkColors.neonPurple.withOpacity(0.35),
                          blurRadius: 14,
                          offset: const Offset(2, 4),
                        ),
                      ],
                    ),
                    child: Center(
                      child: isLoading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.2),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Log In',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(Icons.arrow_forward_rounded, size: 18, color: Colors.white),
                              ],
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // ── "or" Divider ──
                Row(
                  children: [
                    Expanded(child: Divider(color: Colors.white.withOpacity(0.12), thickness: 1)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Text(
                        'or',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          color: CyberpunkColors.textMuted,
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: Colors.white.withOpacity(0.12), thickness: 1)),
                  ],
                ),
                const SizedBox(height: 22),

                // ── Continue with Google Button (Dark Frosted Glass) ──
                GestureDetector(
                  onTap: isLoading ? null : _loginWithGoogle,
                  child: Container(
                    width: double.infinity,
                    height: 52,
                    decoration: BoxDecoration(
                      color: const Color(0xFF14192E).withOpacity(0.7),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.14),
                        width: 1.1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: const BoxDecoration(shape: BoxShape.circle),
                          alignment: Alignment.center,
                          child: Text(
                            'G',
                            style: GoogleFonts.poppins(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF4285F4),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Continue with Google',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 30),

                // ── Footer Link: New student? Create Account ──
                Center(
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pushReplacement(
                      FadeSlidePageRoute(page: const RegisterScreen()),
                    ),
                    behavior: HitTestBehavior.opaque,
                    child: RichText(
                      text: TextSpan(
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          color: CyberpunkColors.textMuted,
                        ),
                        children: const [
                          TextSpan(text: 'New student? '),
                          TextSpan(
                            text: 'Create Account',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: CyberpunkColors.neonCyan,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGlassInputField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required Color iconColor,
    bool isPassword = false,
    bool obscure = false,
    VoidCallback? onToggleObscure,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    ValueChanged<String>? onSubmitted,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0F1426).withOpacity(0.75),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withOpacity(0.12),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.25),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        obscureText: isPassword ? obscure : false,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        onSubmitted: onSubmitted,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: Colors.white,
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: CyberpunkColors.textMuted,
          ),
          prefixIcon: Icon(icon, color: iconColor, size: 20),
          suffixIcon: isPassword
              ? IconButton(
                  icon: Icon(
                    obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    color: CyberpunkColors.textMuted,
                    size: 20,
                  ),
                  onPressed: onToggleObscure,
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
      ),
    );
  }
}
