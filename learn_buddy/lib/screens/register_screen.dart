import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import '../widgets/cyberpunk_decorations.dart';
import '../widgets/page_transitions.dart';
import 'login_screen.dart';
import 'class_selection_screen.dart';
import '../services/auth_service.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  bool obscure = true;
  bool obscureConfirm = true;
  bool isLoading = false;

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    final name = nameController.text.trim();
    final email = emailController.text.trim().toLowerCase();
    final password = passwordController.text;
    final confirm = confirmPasswordController.text;

    if (name.isEmpty || email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF1E243D),
          content: Text('Please fill all required fields', style: TextStyle(color: Colors.white)),
        ),
      );
      return;
    }

    if (password != confirm) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF1E243D),
          content: Text('Passwords do not match', style: TextStyle(color: Colors.white)),
        ),
      );
      return;
    }

    setState(() => isLoading = true);

    // Call Backend Register API (Creates unique user ID in DB)
    final res = await AuthService.register(
      name: name,
      email: email,
      password: password,
      studentClass: 10,
    );

    setState(() => isLoading = false);

    if (res['success'] == true) {
      if (mounted) {
        // Proceed to Screen 4: Class Selection Screen
        Navigator.of(context).pushReplacement(
          FadeSlidePageRoute(
            page: ClassSelectionScreen(user: res['user']),
          ),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF1E243D),
            content: Text(res['message'] ?? 'Registration failed', style: const TextStyle(color: Colors.white)),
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
                const SizedBox(height: 24),

                // ── Title Row ──
                Row(
                  children: [
                    Text(
                      'Create Account',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text('✨', style: TextStyle(fontSize: 22)),
                  ],
                ),
                const SizedBox(height: 6),

                // ── Subtitle ──
                Text(
                  'Start your personalized\nlearning experience',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFFA5B4FC).withOpacity(0.85),
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 28),

                // ── 1. Full Name ──
                _buildGlassInputField(
                  controller: nameController,
                  hint: 'Full Name',
                  icon: Icons.person_outline_rounded,
                  iconColor: CyberpunkColors.neonCyan,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 14),

                // ── 2. Email Address ──
                _buildGlassInputField(
                  controller: emailController,
                  hint: 'Email Address',
                  icon: Icons.mail_outline_rounded,
                  iconColor: CyberpunkColors.neonCyan,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 14),

                // ── 3. Password ──
                _buildGlassInputField(
                  controller: passwordController,
                  hint: 'Password',
                  icon: Icons.lock_outline_rounded,
                  iconColor: CyberpunkColors.neonPurple,
                  isPassword: true,
                  obscure: obscure,
                  textInputAction: TextInputAction.next,
                  onToggleObscure: () => setState(() => obscure = !obscure),
                ),
                const SizedBox(height: 14),

                // ── 4. Confirm Password ──
                _buildGlassInputField(
                  controller: confirmPasswordController,
                  hint: 'Confirm Password',
                  icon: Icons.lock_outline_rounded,
                  iconColor: CyberpunkColors.neonPurple,
                  isPassword: true,
                  obscure: obscureConfirm,
                  textInputAction: TextInputAction.done,
                  onToggleObscure: () => setState(() => obscureConfirm = !obscureConfirm),
                  onSubmitted: (_) => _handleRegister(),
                ),
                const SizedBox(height: 28),

                // ── Primary Button: Create Account ──
                GestureDetector(
                  onTap: isLoading ? null : _handleRegister,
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
                                  'Create Account',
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
                const SizedBox(height: 26),

                // ── Footer: Already have an account? Log In ──
                Center(
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pushReplacement(
                      FadeSlidePageRoute(page: const LoginScreen()),
                    ),
                    behavior: HitTestBehavior.opaque,
                    child: RichText(
                      text: TextSpan(
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          color: CyberpunkColors.textMuted,
                        ),
                        children: const [
                          TextSpan(text: 'Already have an account? '),
                          TextSpan(
                            text: 'Log In',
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
