import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_scale_press.dart';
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
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _otpController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  bool _otpStep = false;
  int _resendCooldown = 0;
  Timer? _cooldownTimer;
  String? _errorMessage;

  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _startCooldown([int seconds = 60]) {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldown = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldown <= 1) {
        timer.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown -= 1);
      }
    });
  }

  Future<void> _sendSignUpOtp({bool isResend = false}) async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    if (!isResend) {
      if (name.isEmpty) {
        setState(() => _errorMessage = 'Please enter your full name.');
        return;
      }
      if (email.isEmpty || !_emailRegex.hasMatch(email)) {
        setState(() => _errorMessage = 'Please enter a valid email address.');
        return;
      }
      if (password.length < 6) {
        setState(() => _errorMessage = 'Password must be at least 6 characters.');
        return;
      }
      if (password != confirmPassword) {
        setState(() => _errorMessage = 'Passwords do not match.');
        return;
      }
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await AuthService.sendEmailOtp(
        email: email,
        purpose: 'register',
      );
      if (!mounted) return;

      if (res['success'] == true) {
        setState(() {
          _otpStep = true;
          _otpController.clear();
        });
        _startCooldown((res['cooldown_seconds'] as num?)?.toInt() ?? 60);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.deepLavender,
            content: Text(
              (res['message'] ?? '6-digit OTP sent to $email').toString(),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        );
      } else {
        setState(() {
          _errorMessage = (res['message'] ??
                  'Could not send OTP. Please check your email and ensure backend server is running.')
              .toString();
        });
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

  Future<void> _submit() async {
    if (_selectedTab == 1 && !_otpStep) {
      await _sendSignUpOtp();
      return;
    }

    final name = _nameController.text.trim();
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text.trim();

    if (_selectedTab == 0 && (email.isEmpty || password.isEmpty)) {
      setState(() => _errorMessage = 'Please enter both email and password.');
      return;
    }
    if (_selectedTab == 1) {
      final otp = _otpController.text.trim();
      if (otp.length != 6) {
        setState(() => _errorMessage = 'Please enter the 6-digit OTP sent to your email.');
        return;
      }
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      Map<String, dynamic>? loggedInUser;

      if (_selectedTab == 0) {
        // 1. Primary Login: Authenticate against FastAPI Backend DB (JWT)
        final backendRes = await AuthService.login(
          email: email,
          password: password,
        );

        if (backendRes['success'] == true) {
          loggedInUser = backendRes['user'] as Map<String, dynamic>?;
        } else {
          // 2. Secondary Fallback: Firebase Auth (for Firebase-only accounts)
          try {
            await FirebaseAuth.instance.signInWithEmailAndPassword(
              email: email,
              password: password,
            );
            loggedInUser = await AuthService.getProfile();
          } on FirebaseAuthException catch (e) {
            if (mounted) {
              final backendMsg = (backendRes['message'] ?? '').toString();
              final isNetworkErr = backendMsg.toLowerCase().contains('network');
              setState(() {
                _errorMessage = isNetworkErr
                    ? (e.message ?? 'Invalid email or password.')
                    : (backendMsg.isNotEmpty
                        ? backendMsg
                        : (e.message ?? 'Invalid email or password.'));
              });
            }
            return;
          }
        }
      } else {
        // 2. Verify 6-digit SMTP Email OTP & Create Verified Student Account in DB
        final backendRes = await AuthService.registerWithOtp(
          name: name,
          email: email,
          password: password,
          otp: _otpController.text.trim(),
          studentClass: 10,
        );

        if (backendRes['success'] == true) {
          loggedInUser = backendRes['user'] as Map<String, dynamic>?;
          // Best-effort sync with Firebase Auth (non-blocking)
          try {
            final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
              email: email,
              password: password,
            );
            if (name.isNotEmpty) {
              await cred.user?.updateDisplayName(name);
            }
          } catch (_) {}
        } else {
          if (mounted) {
            setState(() {
              _errorMessage = (backendRes['message'] ??
                      'Invalid or expired OTP. Please try again.')
                  .toString();
            });
          }
          return;
        }
      }

      if (!mounted) return;
      final cached = loggedInUser ?? AuthService.currentUser;
      if (_selectedTab == 0 && cached != null) {
        Navigator.of(context).pushAndRemoveUntil(
          FadeSlidePageRoute(
            page: HomeScreen(
              studentClass: (cached['student_class'] as num?)?.toInt() ?? 10,
              studentName: (cached['name'] ?? 'Student').toString(),
              avatarIndex: (cached['avatar_index'] as num?)?.toInt() ?? 0,
            ),
          ),
          (route) => false,
        );
      } else {
        Navigator.of(context).pushAndRemoveUntil(
          FadeSlidePageRoute(
            page: StudentDetailsScreen(
              initialUser: cached ?? (name.isNotEmpty ? {'name': name} : null),
            ),
          ),
          (route) => false,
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

  Future<void> _forgotPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorMessage = 'Enter your email above to reset your password.');
      return;
    }
    setState(() => _errorMessage = null);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Password reset link sent to $email'),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message ?? 'Could not send reset email.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Could not send reset email. Please try again.');
    }
  }

  Future<void> _signInWithGoogle() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await AuthService.signInWithGoogle();
      if (!mounted) return;

      if (res['success'] == true) {
        final user = res['user'] as Map<String, dynamic>?;
        final isNewUser = res['is_new_user'] == true;
        final needsOnboarding = isNewUser ||
            (user != null &&
                user['board'] == null &&
                ((user['subjects'] as List?)?.isEmpty ?? true));

        if (needsOnboarding) {
          Navigator.of(context).pushAndRemoveUntil(
            FadeSlidePageRoute(
              page: StudentDetailsScreen(initialUser: user),
            ),
            (route) => false,
          );
        } else {
          Navigator.of(context).pushAndRemoveUntil(
            FadeSlidePageRoute(
              page: HomeScreen(
                studentClass: (user?['student_class'] as num?)?.toInt() ?? 10,
                studentName: (user?['name'] ?? 'Student').toString(),
                avatarIndex: (user?['avatar_index'] as num?)?.toInt() ?? 0,
              ),
            ),
            (route) => false,
          );
        }
      } else if (res['cancelled'] != true) {
        setState(() {
          _errorMessage =
              (res['message'] ?? 'Could not sign in with Google.').toString();
        });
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
    if (_isLoading) return;
    if (provider == 'Google') {
      await _signInWithGoogle();
      return;
    }
    final cached = AuthService.currentUser;
    // Quick one-tap social login into Home, clearing Login from back stack
    Navigator.of(context).pushAndRemoveUntil(
      FadeSlidePageRoute(
        page: HomeScreen(
          studentClass: (cached?['student_class'] as num?)?.toInt() ?? 10,
          studentName: (cached?['name'] ?? 'Amit').toString(),
          avatarIndex: (cached?['avatar_index'] as num?)?.toInt() ?? 0,
        ),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppThemeScope.of(context);
    AppLocale.of(context);

    return Scaffold(
      backgroundColor: AppColors.paper,
      body: LavenderWaveBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
          child: Column(
            children: [
              const SizedBox(height: 18),

              // ── Top Bespoke Logo ──
              const BookLogoWidget(size: 72),
              const SizedBox(height: 14),

              // ── Brand Title ──
              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: 'Learn',
                      style: GoogleFonts.poppins(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.textDark : AppColors.deepLavender,
                        letterSpacing: -0.7,
                      ),
                    ),
                    TextSpan(
                      text: 'Buddy',
                      style: GoogleFonts.poppins(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.primaryText : AppColors.lavender,
                        letterSpacing: -0.7,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ── Segmented Tab Switcher [ Login ] | [ Sign Up ] ──
              SegmentedPillTab(
                tabs: [tr(context, 'auth_login'), tr(context, 'auth_signup')],
                selectedIndex: _selectedTab,
                onTabSelected: (idx) {
                  setState(() {
                    _selectedTab = idx;
                    _otpStep = false;
                    _errorMessage = null;
                  });
                },
              ),
              const SizedBox(height: 24),

              if (_errorMessage != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.errorBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: GoogleFonts.inter(fontSize: 12, color: AppColors.errorText),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              if (_selectedTab == 1 && _otpStep) ...[
                // ── Sign Up Step 2: 6-Digit Email OTP Verification ──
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
                          '6-digit OTP sent to ${_emailController.text.trim().toLowerCase()}. Check your Inbox or Spam folder.',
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
                const SizedBox(height: 16),

                Container(
                  decoration: BoxDecoration(
                    color: AppColors.paperCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderHighlight, width: 1.4),
                    boxShadow: AppColors.cardShadow,
                  ),
                  child: TextField(
                    key: const Key('auth_otp_input'),
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: 6,
                    autofocus: true,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textInputAction: TextInputAction.done,
                    onChanged: (_) {
                      if (_errorMessage != null) setState(() => _errorMessage = null);
                    },
                    onSubmitted: (_) => _submit(),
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
                        vertical: 16,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: _isLoading
                          ? null
                          : () {
                              setState(() {
                                _otpStep = false;
                                _errorMessage = null;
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
                      onPressed: (_isLoading || _resendCooldown > 0)
                          ? null
                          : () => _sendSignUpOtp(isResend: true),
                      child: Text(
                        _resendCooldown > 0
                            ? 'Resend OTP in ${_resendCooldown}s'
                            : 'Resend OTP',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _resendCooldown > 0
                              ? AppColors.textSubtle
                              : AppColors.primaryAction,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ] else ...[
                // ── Full Name Input Field (Sign Up only) ──
                if (_selectedTab == 1) ...[
                  _buildInputField(
                    key: const Key('auth_name_input'),
                    controller: _nameController,
                    hintText: tr(context, 'full_name_hint'),
                    prefixIcon: Icons.person_outline_rounded,
                    keyboardType: TextInputType.name,
                  ),
                  const SizedBox(height: 14),
                ],

                // ── Email Input Field ──
                _buildInputField(
                  key: const Key('auth_email_input'),
                  controller: _emailController,
                  hintText: tr(context, 'email_hint'),
                  prefixIcon: Icons.mail_outline_rounded,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 14),

                // ── Password Input Field ──
                _buildInputField(
                  key: const Key('auth_password_input'),
                  controller: _passwordController,
                  hintText: tr(context, 'password_hint'),
                  prefixIcon: Icons.lock_outline_rounded,
                  obscureText: _obscurePassword,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                      color: AppColors.textMuted,
                      size: 20,
                    ),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),

                // ── Confirm Password (Sign Up) OR Forgot Password (Login) ──
                if (_selectedTab == 1) ...[
                  const SizedBox(height: 14),
                  _buildInputField(
                    key: const Key('auth_confirm_password_input'),
                    controller: _confirmPasswordController,
                    hintText: tr(context, 'confirm_password_hint'),
                    prefixIcon: Icons.lock_outline_rounded,
                    obscureText: _obscureConfirmPassword,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureConfirmPassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: AppColors.textMuted,
                        size: 20,
                      ),
                      onPressed: () => setState(
                        () => _obscureConfirmPassword = !_obscureConfirmPassword,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                ] else ...[
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _isLoading ? null : _forgotPassword,
                      child: Text(
                        tr(context, 'forgot_password'),
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],

              // ── Action Button: Login → / Send Verification OTP → / Verify OTP & Sign Up → ──
              _isLoading
                  ? Center(
                      child: CircularProgressIndicator(color: AppColors.primaryAction),
                    )
                  : LavenderButton(
                      key: Key(_selectedTab == 0
                          ? 'auth_login_btn'
                          : (_otpStep ? 'auth_verify_otp_btn' : 'auth_send_otp_btn')),
                      label: _selectedTab == 0
                          ? tr(context, 'auth_login')
                          : (_otpStep
                              ? 'Verify OTP & Sign Up'
                              : 'Send Verification OTP'),
                      onTap: _submit,
                    ),

              const SizedBox(height: 24),

              // ── "or continue with" Divider ──
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 1,
                      color: AppColors.divider,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      tr(context, 'or_continue_with'),
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSubtle,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 1,
                      color: AppColors.divider,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── Social Login Button: Google Only ──
              Center(
                child: AnimatedScalePress(
                  child: Opacity(
                    opacity: _isLoading ? 0.5 : 1.0,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.paperCard,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: AppColors.cardBorder, width: 1.3),
                        boxShadow: AppColors.cardShadow,
                      ),
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(28),
                        child: InkWell(
                          key: const Key('google_signin_btn'),
                          onTap: _isLoading ? null : () => _socialLogin('Google'),
                          borderRadius: BorderRadius.circular(28),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 13,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const _GoogleGMark(size: 20),
                                const SizedBox(width: 10),
                                Text(
                                  'Continue with Google',
                                  style: GoogleFonts.poppins(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInputField({
    Key? key,
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppColors.cardShadow,
      ),
      child: TextField(
        key: key,
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        onChanged: (_) {
          if (_errorMessage != null) setState(() => _errorMessage = null);
        },
        style: GoogleFonts.inter(
          fontSize: 14.5,
          color: AppColors.textDark,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          filled: true,
          fillColor: AppColors.paperCard,
          hintText: hintText,
          hintStyle: GoogleFonts.inter(
            fontSize: 14,
            color: AppColors.textSubtle,
          ),
          prefixIcon: Icon(prefixIcon, color: AppColors.textMuted, size: 20),
          suffixIcon: suffixIcon,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: AppColors.cardBorder, width: 1.2),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: AppColors.cardBorder, width: 1.2),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: AppColors.primaryAction, width: 1.8),
          ),
        ),
      ),
    );
  }

  Widget _buildSocialButton({
    required VoidCallback? onTap,
    required Widget child,
  }) {
    return AnimatedScalePress(
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1.0,
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: AppColors.paperCard,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.cardBorder, width: 1.2),
            boxShadow: AppColors.cardShadow,
          ),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              onTap: onTap,
              customBorder: const CircleBorder(),
              splashColor: AppColors.lavender.withOpacity(0.16),
              highlightColor: AppColors.lavender.withOpacity(0.08),
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }
}

class _GoogleGMark extends StatelessWidget {
  final double size;
  const _GoogleGMark({this.size = 20});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleGPainter()),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.19;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: (size.width - stroke) / 2,
    );

    Paint arcPaint(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Red top-left arc
    canvas.drawArc(rect, -math.pi * 0.78, math.pi * 0.56, false,
        arcPaint(const Color(0xFFEA4335)));
    // Yellow left-bottom arc
    canvas.drawArc(rect, math.pi * 0.76, math.pi * 0.46, false,
        arcPaint(const Color(0xFFFBBC05)));
    // Green bottom arc
    canvas.drawArc(rect, math.pi * 0.24, math.pi * 0.54, false,
        arcPaint(const Color(0xFF34A853)));
    // Blue right arc
    canvas.drawArc(rect, -math.pi * 0.04, math.pi * 0.30, false,
        arcPaint(const Color(0xFF4285F4)));

    // Blue horizontal crossbar
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    canvas.drawLine(
      Offset(size.width * 0.52, size.height * 0.50),
      Offset(size.width * 0.95, size.height * 0.50),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
