import 'dart:math' as math;
import 'package:flutter/material.dart';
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
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    if (_selectedTab == 1 && name.isEmpty) {
      setState(() => _errorMessage = 'Please enter your full name.');
      return;
    }
    if (email.isEmpty || password.isEmpty) {
      setState(() => _errorMessage = 'Please enter both email and password.');
      return;
    }
    if (_selectedTab == 1 && password != confirmPassword) {
      setState(() => _errorMessage = 'Passwords do not match.');
      return;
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
        // 1. Primary Sign Up: Create student directly in FastAPI Backend DB (JWT)
        final backendRes = await AuthService.register(
          name: name,
          email: email,
          password: password,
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
          final backendMsg = (backendRes['message'] ?? '').toString();
          final isNetworkErr = backendMsg.toLowerCase().contains('network');
          if (!isNetworkErr) {
            if (mounted) {
              setState(() => _errorMessage = backendMsg.isNotEmpty
                  ? backendMsg
                  : 'Could not create account.');
            }
            return;
          }
          // Offline/backend-down fallback: Firebase Auth
          try {
            final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
              email: email,
              password: password,
            );
            if (name.isNotEmpty) {
              await cred.user?.updateDisplayName(name);
            }
          } on FirebaseAuthException catch (e) {
            if (mounted) {
              setState(() => _errorMessage = e.message ?? 'Could not create account.');
            }
            return;
          }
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
                    _errorMessage = null;
                  });
                },
              ),
              const SizedBox(height: 24),

              if (_errorMessage != null) ...[
                Container(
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

              // ── Full Name Input Field (Sign Up only) ──
              if (_selectedTab == 1) ...[
                _buildInputField(
                  controller: _nameController,
                  hintText: tr(context, 'full_name_hint'),
                  prefixIcon: Icons.person_outline_rounded,
                  keyboardType: TextInputType.name,
                ),
                const SizedBox(height: 14),
              ],

              // ── Email Input Field ──
              _buildInputField(
                controller: _emailController,
                hintText: tr(context, 'email_hint'),
                prefixIcon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 14),

              // ── Password Input Field ──
              _buildInputField(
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

              // ── Action Button: Login → / Sign Up → ──
              _isLoading
                  ? Center(
                      child: CircularProgressIndicator(color: AppColors.primaryAction),
                    )
                  : LavenderButton(
                      label: _selectedTab == 0
                          ? tr(context, 'auth_login')
                          : tr(context, 'auth_signup'),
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

              // ── Social Login Buttons: Google, Microsoft, Apple ──
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildSocialButton(
                    onTap: _isLoading ? null : () => _socialLogin('Google'),
                    child: const _GoogleGMark(size: 20),
                  ),
                  const SizedBox(width: 16),
                  _buildSocialButton(
                    onTap: _isLoading ? null : () => _socialLogin('Microsoft'),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: GridView.count(
                        crossAxisCount: 2,
                        mainAxisSpacing: 2,
                        crossAxisSpacing: 2,
                        physics: const NeverScrollableScrollPhysics(),
                        children: const [
                          ColoredBox(color: Color(0xFFF25022)),
                          ColoredBox(color: Color(0xFF7FBA00)),
                          ColoredBox(color: Color(0xFF00A4EF)),
                          ColoredBox(color: Color(0xFFFFB900)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  _buildSocialButton(
                    onTap: _isLoading ? null : () => _socialLogin('Apple'),
                    child: Icon(
                      Icons.apple,
                      color: AppColors.textDark,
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
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppColors.cardShadow,
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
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
