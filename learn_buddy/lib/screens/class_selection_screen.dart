import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import '../widgets/cyberpunk_decorations.dart';
import '../widgets/page_transitions.dart';
import 'student_details_screen.dart';
import '../services/auth_service.dart';

class ClassSelectionScreen extends StatefulWidget {
  final Map<String, dynamic>? user;

  const ClassSelectionScreen({super.key, this.user});

  @override
  State<ClassSelectionScreen> createState() => _ClassSelectionScreenState();
}

class _ClassSelectionScreenState extends State<ClassSelectionScreen> {
  int selectedClass = 10;
  bool isSaving = false;

  Future<void> _handleContinue() async {
    setState(() => isSaving = true);

    // Save selected class
    await AuthService.updateDetails(
      studentClass: selectedClass,
    );

    setState(() => isSaving = false);

    if (mounted) {
      // Navigate to Screen 5: Student Details
      final updatedUser = Map<String, dynamic>.from(widget.user ?? {});
      updatedUser['student_class'] = selectedClass;

      Navigator.of(context).pushReplacement(
        FadeSlidePageRoute(
          page: StudentDetailsScreen(initialUser: updatedUser),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CyberpunkColors.bgDark,
      body: CyberpunkBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row with Back Button & Sparkles
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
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
                    const Text('✨', style: TextStyle(fontSize: 22)),
                  ],
                ),
                const SizedBox(height: 28),

                // Title: Which Class Are You In?
                Text(
                  'Which Class Are You In?',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),

                // Subtitle
                Text(
                  'Choose your current academic class',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFFA5B4FC).withOpacity(0.85),
                  ),
                ),
                const SizedBox(height: 32),

                // Option 1: Class 10th Card
                _buildClassCard(
                  classNum: 10,
                  title: 'Class 10th',
                  subtitle: 'Build a strong foundation for your future board exams',
                  icon: Icons.school_rounded,
                  iconColor: CyberpunkColors.neonCyan,
                  isSelected: selectedClass == 10,
                ),
                const SizedBox(height: 18),

                // Option 2: Class 12th Card
                _buildClassCard(
                  classNum: 12,
                  title: 'Class 12th',
                  subtitle: 'Excel in your board exams and explore career options',
                  icon: Icons.school_rounded,
                  iconColor: CyberpunkColors.neonPurple,
                  isSelected: selectedClass == 12,
                ),

                const Spacer(),

                // Primary Button: Continue ➔
                GestureDetector(
                  onTap: isSaving ? null : _handleContinue,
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
                      child: isSaving
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.2),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Continue',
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
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildClassCard({
    required int classNum,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required bool isSelected,
  }) {
    return GestureDetector(
      onTap: () => setState(() => selectedClass = classNum),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF141933).withOpacity(0.85)
              : const Color(0xFF0F1326).withOpacity(0.65),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? CyberpunkColors.neonCyan
                : Colors.white.withOpacity(0.12),
            width: isSelected ? 1.8 : 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? CyberpunkColors.neonCyan.withOpacity(0.2)
                  : Colors.black.withOpacity(0.25),
              blurRadius: isSelected ? 16 : 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Graduation Cap Icon
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: isSelected
                    ? iconColor.withOpacity(0.2)
                    : const Color(0xFF1E243D),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? iconColor.withOpacity(0.5) : Colors.transparent,
                ),
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: isSelected ? iconColor : Colors.white70, size: 24),
            ),
            const SizedBox(width: 14),

            // Class Title & Subtitle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w400,
                      color: CyberpunkColors.textMuted,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),

            // Radio Button
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? CyberpunkColors.neonCyan : Colors.white.withOpacity(0.35),
                  width: 2.0,
                ),
              ),
              alignment: Alignment.center,
              child: isSelected
                  ? Container(
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: CyberpunkColors.neonCyan,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
