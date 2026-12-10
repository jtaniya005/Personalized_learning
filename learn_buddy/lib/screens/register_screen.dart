import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/page_transitions.dart';
import '../widgets/three_d_icons.dart';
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
  final otpController = TextEditingController();

  bool obscure = true;
  bool obscureConfirm = true;
  bool isLoading = false;
  bool otpStep = false;
  int resendCooldown = 0;
  Timer? _cooldownTimer;
  String? formError;

  static final RegExp _emailRegex =
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    otpController.dispose();
    super.dispose();
  }

  void _startCooldown([int seconds = 60]) {
    _cooldownTimer?.cancel();
    setState(() => resendCooldown = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (resendCooldown <= 1) {
        timer.cancel();
        setState(() => resendCooldown = 0);
      } else {
        setState(() => resendCooldown -= 1);
      }
    });
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isError ? AppColors.errorAction : AppColors.deepLavender,
        content: Text(message, style: const TextStyle(color: Colors.white)),
      ),
    );
  }

  Future<void> _handleSendOtp({bool isResend = false}) async {
    final name = nameController.text.trim();
    final email = emailController.text.trim().toLowerCase();
    final password = passwordController.text;
    final confirm = confirmPasswordController.text;

    if (!isResend) {
      if (name.isEmpty || email.isEmpty || password.isEmpty) {
        setState(() => formError = 'Please fill all required fields.');
        return;
      }
      if (!_emailRegex.hasMatch(email)) {
        setState(() => formError = 'Please enter a valid email address.');
        return;
      }
      if (password.length < 6) {
        setState(() => formError = 'Password must be at least 6 characters.');
        return;
      }
      if (password != confirm) {
        setState(() => formError = 'Passwords do not match.');
        return;
      }
    }

    setState(() {
      isLoading = true;
      formError = null;
    });

    final res = await AuthService.sendEmailOtp(
      email: email,
      purpose: 'register',
    );

    if (!mounted) return;
    setState(() => isLoading = false);

    if (res['success'] == true) {
      setState(() {
        otpStep = true;
        otpController.clear();
      });
      _startCooldown((res['cooldown_seconds'] as num?)?.toInt() ?? 60);
      _showSnack(
        (res['message'] ?? '6-digit OTP sent to $email').toString(),
      );
    } else {
      final msg = (res['message'] ?? 'Could not send OTP to this email.').toString();
      setState(() => formError = msg);
      _showSnack(msg, isError: true);
    }
  }

  Future<void> _handleVerifyAndRegister() async {
    final name = nameController.text.trim();
    final email = emailController.text.trim().toLowerCase();
    final password = passwordController.text;
    final otp = otpController.text.trim();

    if (otp.length != 6) {
      setState(() => formError = 'Please enter the 6-digit OTP sent to your email.');
      return;
    }

    setState(() {
      isLoading = true;
      formError = null;
    });

    final res = await AuthService.registerWithOtp(
      name: name,
      email: email,
      password: password,
      otp: otp,
      studentClass: 10,
    );

    if (!mounted) return;
    setState(() => isLoading = false);

    if (res['success'] == true) {
      Navigator.of(context).pushReplacement(
        FadeSlidePageRoute(
          page: ClassSelectionScreen(user: res['user']),
        ),
      );
    } else {
      final msg = (res['message'] ?? 'Invalid or expired OTP.').toString();
      setState(() => formError = msg);
      _showSnack(msg, isError: true);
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
              if (otpStep || canPop)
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
                    onPressed: () {
                      if (otpStep) {
                        setState(() {
                          otpStep = false;
                          formError = null;
                        });
                      } else {
                        Navigator.of(context).pop();
                      }
                    },
                  ),
                ),
              const SizedBox(height: 24),

              // ── Title Row ──
              Row(
                children: [
                  Flexible(
                    child: Text(
                      otpStep ? 'Verify Your Email' : tr(context, 'register_title'),
                      style: GoogleFonts.poppins(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ThreeDIconBadge.sparkle(size: 34),
                ],
              ),
              const SizedBox(height: 6),

              // ── Subtitle ──
              Text(
                otpStep
                    ? 'Enter the 6-digit OTP we sent to ${emailController.text.trim().toLowerCase()}'
                    : tr(context, 'register_sub'),
                style: GoogleFonts.inter(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textMuted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 28),

              if (!otpStep) ...[
                // ── 1. Full Name ──
                _buildInputField(
                  key: const Key('register_name_input'),
                  controller: nameController,
                  hint: tr(context, 'full_name_hint'),
                  icon: Icons.person_outline_rounded,
                  iconColor: AppColors.primaryAction,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 14),

                // ── 2. Email Address ──
                _buildInputField(
                  key: const Key('register_email_input'),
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
                  key: const Key('register_password_input'),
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
                  key: const Key('register_confirm_password_input'),
                  controller: confirmPasswordController,
                  hint: tr(context, 'confirm_password_hint'),
                  icon: Icons.lock_outline_rounded,
                  iconColor: AppColors.lavender,
                  isPassword: true,
                  obscure: obscureConfirm,
                  textInputAction: TextInputAction.done,
                  onToggleObscure: () =>
                      setState(() => obscureConfirm = !obscureConfirm),
                  onSubmitted: (_) => _handleSendOtp(),
                ),
              ] else ...[
                // ── Step 2: 6-Digit Email OTP Verification ──
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.lavenderTint,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderHighlight),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.mark_email_read_outlined,
                        color: AppColors.primaryText,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Check your inbox (or Spam folder) for your 6-digit Learn Buddy OTP.',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: AppColors.textDark,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                Container(
                  decoration: BoxDecoration(
                    color: AppColors.paperCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderHighlight, width: 1.4),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.deepLavender.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: TextField(
                    key: const Key('register_otp_input'),
                    controller: otpController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: 6,
                    autofocus: true,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textInputAction: TextInputAction.done,
                    onChanged: (_) {
                      if (formError != null) setState(() => formError = null);
                    },
                    onSubmitted: (_) => _handleVerifyAndRegister(),
                    style: GoogleFonts.poppins(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 12,
                      color: AppColors.textDark,
                    ),
                    decoration: InputDecoration(
                      filled: false,
                      counterText: '',
                      hintText: '• • • • • •',
                      hintStyle: GoogleFonts.poppins(
                        fontSize: 22,
                        letterSpacing: 8,
                        color: AppColors.textSubtle,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 18,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: isLoading
                          ? null
                          : () {
                              setState(() {
                                otpStep = false;
                                formError = null;
                              });
                            },
                      child: Text(
                        'Change Email',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: (isLoading || resendCooldown > 0)
                          ? null
                          : () => _handleSendOtp(isResend: true),
                      child: Text(
                        resendCooldown > 0
                            ? 'Resend OTP in ${resendCooldown}s'
                            : 'Resend OTP',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: resendCooldown > 0
                              ? AppColors.textSubtle
                              : AppColors.primaryAction,
                        ),
                      ),
                    ),
                  ],
                ),
              ],

              if (formError != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.errorBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    formError!,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: AppColors.errorText,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // ── Primary Button ──
              isLoading
                  ? Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primaryAction,
                      ),
                    )
                  : LavenderButton(
                      key: Key(otpStep
                          ? 'verify_register_otp_btn'
                          : 'send_register_otp_btn'),
                      label: otpStep
                          ? 'Verify OTP & Create Account'
                          : 'Send Verification OTP',
                      onTap: otpStep ? _handleVerifyAndRegister : _handleSendOtp,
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
    Key? key,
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
        key: key,
        controller: controller,
        obscureText: isPassword ? obscure : false,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        onChanged: (_) {
          if (formError != null) setState(() => formError = null);
        },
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
