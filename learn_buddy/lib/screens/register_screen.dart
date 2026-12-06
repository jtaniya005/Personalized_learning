import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/lavender_widgets.dart';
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
          backgroundColor: AppColors.deepLavender,
          content: Text('Please fill all required fields', style: TextStyle(color: Colors.white)),
        ),
      );
      return;
    }

    if (password != confirm) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.deepLavender,
          content: Text('Passwords do not match', style: TextStyle(color: Colors.white)),
        ),
      );
      return;
    }

    setState(() => isLoading = true);

    final res = await AuthService.register(
      name: name,
      email: email,
      password: password,
      studentClass: 10,
    );

    setState(() => isLoading = false);

    if (res['success'] == true) {
      if (mounted) {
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
            backgroundColor: AppColors.deepLavender,
            content: Text(res['message'] ?? 'Registration failed', style: const TextStyle(color: Colors.white)),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    AppLocale.of(context);
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: LavenderWaveBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Top Bar: Back Button ──
              if (canPop)
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.paperCard,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.borderWarm),
                  ),
                  child: IconButton(
                    icon: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 17,
                      color: AppColors.textDark,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              const SizedBox(height: 24),

              // ── Title Row ──
              Row(
                children: [
                  Flexible(
                    child: Text(
                      tr(context, 'register_title'),
                      style: GoogleFonts.poppins(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text('✨', style: TextStyle(fontSize: 22)),
                ],
              ),
              const SizedBox(height: 6),

              // ── Subtitle ──
              Text(
                tr(context, 'register_sub'),
                style: GoogleFonts.inter(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textMuted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 28),

              // ── 1. Full Name ──
              _buildInputField(
                controller: nameController,
                hint: tr(context, 'full_name_hint'),
                icon: Icons.person_outline_rounded,
                iconColor: AppColors.primaryAction,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 14),

              // ── 2. Email Address ──
              _buildInputField(
                controller: emailController,
                hint: tr(context, 'email_hint'),
                icon: Icons.mail_outline_rounded,
                iconColor: AppColors.primaryAction,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 14),

              // ── 3. Password ──
              _buildInputField(
                controller: passwordController,
                hint: tr(context, 'password_hint'),
                icon: Icons.lock_outline_rounded,
                iconColor: AppColors.lavender,
                isPassword: true,
                obscure: obscure,
                textInputAction: TextInputAction.next,
                onToggleObscure: () => setState(() => obscure = !obscure),
              ),
              const SizedBox(height: 14),

              // ── 4. Confirm Password ──
              _buildInputField(
                controller: confirmPasswordController,
                hint: tr(context, 'confirm_password_hint'),
                icon: Icons.lock_outline_rounded,
                iconColor: AppColors.lavender,
                isPassword: true,
                obscure: obscureConfirm,
                textInputAction: TextInputAction.done,
                onToggleObscure: () => setState(() => obscureConfirm = !obscureConfirm),
                onSubmitted: (_) => _handleRegister(),
              ),
              const SizedBox(height: 28),

              // ── Primary Button: Create Account ──
              isLoading
                  ? Center(
                      child: CircularProgressIndicator(color: AppColors.primaryAction),
                    )
                  : LavenderButton(
                      label: tr(context, 'auth_new'),
                      onTap: _handleRegister,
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
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: AppColors.textMuted,
                      ),
                      children: [
                        TextSpan(text: tr(context, 'already_have_account')),
                        TextSpan(
                          text: tr(context, 'login_link'),
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryAction,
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
    );
  }

  Widget _buildInputField({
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
        color: AppColors.paperCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderWarm, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepLavender.withOpacity(0.04),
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
        style: GoogleFonts.inter(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: AppColors.textDark,
        ),
        decoration: InputDecoration(
          filled: false,
          hintText: hint,
          hintStyle: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: AppColors.textSubtle,
          ),
          prefixIcon: Icon(icon, color: iconColor, size: 20),
          suffixIcon: isPassword
              ? IconButton(
                  icon: Icon(
                    obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    color: AppColors.textMuted,
                    size: 20,
                  ),
                  onPressed: onToggleObscure,
                )
              : null,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
      ),
    );
  }
}
