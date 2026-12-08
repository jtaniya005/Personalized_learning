import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../state/app_settings.dart';
import '../widgets/lavender_widgets.dart';
import 'home_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PhoneOtpScreen extends StatefulWidget {
  final bool isRegister;
  const PhoneOtpScreen({super.key, required this.isRegister});

  @override
  State<PhoneOtpScreen> createState() => _PhoneOtpScreenState();
}

class _PhoneOtpScreenState extends State<PhoneOtpScreen> {
  bool otpSent = false;
  bool isLoading = false;
  String? _verificationId;
  final phoneController = TextEditingController();
  final List<TextEditingController> otpControllers =
      List.generate(6, (_) => TextEditingController()); // Firebase OTP is 6 digits
  final List<FocusNode> otpFocusNodes = List.generate(6, (_) => FocusNode());
  final List<FocusNode> otpKeyFocusNodes =
      List.generate(6, (_) => FocusNode(skipTraversal: true));

  @override
  void dispose() {
    phoneController.dispose();
    for (var c in otpControllers) {
      c.dispose();
    }
    for (var f in otpFocusNodes) {
      f.dispose();
    }
    for (var f in otpKeyFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _goHome() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const HomeScreen(
          studentClass: 10,
          studentName: 'Student',
          avatarIndex: 0,
        ),
      ),
      (route) => false,
    );
  }

  Future<void> _sendOtp() async {
    final phone = phoneController.text.trim();
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your phone number.')),
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phone,
        verificationCompleted: (PhoneAuthCredential credential) async {
          try {
            await FirebaseAuth.instance.signInWithCredential(credential);
            if (mounted) {
              setState(() => isLoading = false);
              _goHome();
            }
          } catch (e) {
            if (mounted) {
              setState(() => isLoading = false);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Auto-verification failed: ${e.toString()}')),
              );
            }
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          if (mounted) {
            setState(() => isLoading = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(e.message ?? 'Verification failed')),
            );
          }
        },
        codeSent: (String verificationId, int? resendToken) {
          if (mounted) {
            setState(() {
              isLoading = false;
              otpSent = true;
              _verificationId = verificationId;
            });
          }
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          _verificationId = verificationId;
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() => isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not send OTP: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _verifyOtp() async {
    if (_verificationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please request an OTP code first.')),
      );
      return;
    }
    final code = otpControllers.map((c) => c.text).join();
    if (code.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter all 6 digits of the code.')),
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: code,
      );
      await FirebaseAuth.instance.signInWithCredential(credential);
      if (mounted) {
        setState(() => isLoading = false);
        _goHome();
      }
    } catch (e) {
      if (mounted) {
        setState(() => isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid code')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    AppLocale.of(context);

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(title: const Text('')),
      body: LavenderWaveBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(otpSent ? tr(context, 'enter_code') : tr(context, 'verify_phone'),
                  style: Theme.of(context).textTheme.displayLarge),
              const SizedBox(height: 8),
              Text(
                otpSent
                    ? 'We sent a 6-digit code to ${phoneController.text.isEmpty ? 'your number' : phoneController.text}.'
                    : widget.isRegister
                        ? "We'll text you a code to confirm it's you."
                        : "We'll text you a code to log you in.",
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 28),

              if (!otpSent) ...[
                LavenderCard(
                  padding: const EdgeInsets.all(14),
                  child: TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      hintText: '+91 98765 43210',
                      prefixIcon: Icon(Icons.phone_android_rounded, size: 20),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                isLoading
                    ? Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primaryAction,
                        ),
                      )
                    : LavenderButton(
                        label: tr(context, 'send_code'),
                        onTap: _sendOtp,
                      ),
              ] else ...[
                Row(
                  children: List.generate(6, (i) {
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: i < 5 ? 8 : 0),
                        child: KeyboardListener(
                          focusNode: otpKeyFocusNodes[i],
                          onKeyEvent: (event) {
                            if (event is KeyDownEvent &&
                                event.logicalKey == LogicalKeyboardKey.backspace &&
                                otpControllers[i].text.isEmpty &&
                                i > 0) {
                              otpFocusNodes[i - 1].requestFocus();
                            }
                          },
                          child: TextField(
                            controller: otpControllers[i],
                            focusNode: otpFocusNodes[i],
                            textAlign: TextAlign.center,
                            keyboardType: TextInputType.number,
                            maxLength: 1,
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(fontSize: 22),
                            decoration: const InputDecoration(
                              counterText: '',
                              contentPadding: EdgeInsets.symmetric(vertical: 12),
                            ),
                            onChanged: (val) {
                              if (val.isNotEmpty && i < 5) {
                                otpFocusNodes[i + 1].requestFocus();
                              } else if (val.isEmpty && i > 0) {
                                otpFocusNodes[i - 1].requestFocus();
                              }
                            },
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 20),
                isLoading
                    ? Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primaryAction,
                        ),
                      )
                    : LavenderButton(
                        label: tr(context, 'verify_continue'),
                        onTap: _verifyOtp,
                      ),
                const SizedBox(height: 12),
                Center(
                  child: TextButton(
                    onPressed: () => setState(() {
                      otpSent = false;
                      for (var c in otpControllers) {
                        c.clear();
                      }
                    }),
                    child: Text(tr(context, 'resend'),
                        style: Theme.of(context).textTheme.bodyMedium),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
