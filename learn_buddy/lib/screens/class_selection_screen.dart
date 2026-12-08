import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/page_transitions.dart';
import '../widgets/three_d_icons.dart';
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

    await AuthService.updateDetails(
      studentClass: selectedClass,
    );

    if (!mounted) return;
    setState(() => isSaving = false);

    final updatedUser = Map<String, dynamic>.from(widget.user ?? {});
    updatedUser['student_class'] = selectedClass;

    Navigator.of(context).pushReplacement(
      FadeSlidePageRoute(
        page: StudentDetailsScreen(initialUser: updatedUser),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    AppLocale.of(context);
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: LavenderWaveBackground(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 32).clamp(0.0, double.infinity),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top Row with Back Button & Sparkles
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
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
                            )
                          else
                            const SizedBox(width: 42, height: 42),
                          ThreeDIconBadge.sparkle(size: 36),
                        ],
                      ),
                      const SizedBox(height: 28),

                      // Title: Which Class Are You In?
                      Text(
                        tr(context, 'which_class'),
                        style: GoogleFonts.poppins(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Subtitle
                      Text(
                        tr(context, 'choose_class_sub'),
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w400,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 32),

                      // Option 1: Class 10th Card
                      _buildClassCard(
                        classNum: 10,
                        title: tr(context, 'class_10_title'),
                        subtitle: tr(context, 'class_10_sub'),
                        icon: Icons.school_rounded,
                        iconColor: AppColors.primaryText,
                        isSelected: selectedClass == 10,
                      ),
                      const SizedBox(height: 18),

                      // Option 2: Class 12th Card
                      _buildClassCard(
                        classNum: 12,
                        title: tr(context, 'class_12_title'),
                        subtitle: tr(context, 'class_12_sub'),
                        icon: Icons.school_rounded,
                        iconColor: AppColors.primaryText,
                        isSelected: selectedClass == 12,
                      ),
                      const SizedBox(height: 28),
                    ],
                  ),

                  // Primary Button: Continue ➔
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: isSaving
                        ? Center(
                            child: CircularProgressIndicator(
                                color: AppColors.primaryAction),
                          )
                        : LavenderButton(
                            label: tr(context, 'onb_continue'),
                            onTap: _handleContinue,
                          ),
                  ),
                ],
              ),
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
          color: isSelected ? AppColors.lavenderTint : AppColors.paperCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.primaryAction : AppColors.rule,
            width: isSelected ? 1.8 : 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.deepLavender.withOpacity(isSelected ? 0.12 : 0.04),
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
                    ? iconColor.withOpacity(0.16)
                    : AppColors.lavenderSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected ? iconColor.withOpacity(0.4) : Colors.transparent,
                ),
              ),
              alignment: Alignment.center,
              child: Icon(
                icon,
                color: isSelected ? iconColor : AppColors.textMuted,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),

            // Class Title & Subtitle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w400,
                      color: AppColors.textMuted,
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
                  color: isSelected ? AppColors.primaryAction : AppColors.borderHighlight,
                  width: 2.0,
                ),
              ),
              alignment: Alignment.center,
              child: isSelected
                  ? Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.primaryAction,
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
