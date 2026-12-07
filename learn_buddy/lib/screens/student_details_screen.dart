import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dotted_border/dotted_border.dart';

import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/page_transitions.dart';
import '../services/auth_service.dart';
import 'home_screen.dart';

class StudentDetailsScreen extends StatefulWidget {
  final Map<String, dynamic>? initialUser;

  const StudentDetailsScreen({super.key, this.initialUser});

  @override
  State<StudentDetailsScreen> createState() => _StudentDetailsScreenState();
}

enum OnboardingStep { details, marksheetUpload, marksheetReview, planReveal }

class _StudentDetailsScreenState extends State<StudentDetailsScreen> {
  OnboardingStep currentStep = OnboardingStep.marksheetUpload;

  // Step 1: Details
  final nameController = TextEditingController(text: 'Amit');
  final schoolController = TextEditingController(text: 'Delhi Public School');
  int selectedClass = 10;
  int selectedAvatarIndex = 0;
  String selectedBoard = 'CBSE';
  String selectedStream = 'Science';

  // Step 2 & 3: Marksheet (Screen 5 & 6)
  bool isUploading = false;
  String? uploadedFileName;
  String? ocrError;
  List<String> ocrWarnings = [];

  List<Map<String, dynamic>> extractedMarks = [
    {'subject': 'Physics', 'icon': Icons.science_outlined, 'obtained': 72, 'total': 100, 'percent': 72},
    {'subject': 'Chemistry', 'icon': Icons.biotech_outlined, 'obtained': 68, 'total': 100, 'percent': 68},
    {'subject': 'Maths', 'icon': Icons.calculate_outlined, 'obtained': 95, 'total': 100, 'percent': 95},
    {'subject': 'English', 'icon': Icons.menu_book_rounded, 'obtained': 78, 'total': 100, 'percent': 78},
  ];

  @override
  void initState() {
    super.initState();
    final user = widget.initialUser ?? AuthService.currentUser;
    if (user != null) {
      if (user['name'] != null) nameController.text = user['name'].toString();
      if (user['student_class'] != null) {
        selectedClass = (user['student_class'] as num?)?.toInt() ?? 10;
      }
      if (user['avatar_index'] != null) {
        selectedAvatarIndex = (user['avatar_index'] as num?)?.toInt() ?? 0;
      }
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    schoolController.dispose();
    super.dispose();
  }

  // ── File Picking (Camera / Gallery / PDF) ──
  Future<void> _pickFile(bool isCamera, bool isPdf) async {
    setState(() {
      isUploading = true;
      ocrError = null;
      ocrWarnings = [];
    });

    try {
      Uint8List? fileBytes;
      String? fileName;

      if (isPdf) {
        final result = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
          withData: true,
        );
        if (result != null && result.files.single.bytes != null) {
          fileBytes = result.files.single.bytes;
          fileName = result.files.single.name;
        }
      } else {
        final picker = ImagePicker();
        final picked = await picker.pickImage(
          source: isCamera ? ImageSource.camera : ImageSource.gallery,
        );
        if (picked != null) {
          fileBytes = await picked.readAsBytes();
          fileName = picked.name;
        }
      }

      if (fileBytes == null || fileName == null) {
        if (mounted) setState(() => isUploading = false);
        return;
      }

      uploadedFileName = fileName;

      // Call Backend Marksheet Extract & 10th/12th Validation
      final extractRes = await AuthService.extractMarksheet(fileBytes, fileName);
      if (!mounted) return;
      if (extractRes['success'] == true) {
        final data = extractRes['data'];
        final marksList = data['marks'] as List? ?? [];
        if (marksList.isNotEmpty) {
          extractedMarks = marksList.map((m) {
            final sub = (m['subject'] ?? 'Subject').toString();
            final obt = (m['marks_obtained'] as num?)?.toInt() ?? 70;
            final tot = (m['total_marks'] as num?)?.toInt() ?? 100;
            return {
              'subject': sub,
              'icon': _getSubjectIcon(sub),
              'obtained': obt,
              'total': tot,
              'percent': tot > 0 ? ((obt / tot) * 100).round() : 0,
            };
          }).toList();
          setState(() {
            isUploading = false;
            ocrError = null;
            currentStep = OnboardingStep.marksheetReview;
          });
        } else {
          setState(() {
            isUploading = false;
            ocrError =
                'Could not detect subjects in "$fileName". Please upload a clearer marksheet or try Sample Data below.';
          });
        }
      } else {
        setState(() {
          isUploading = false;
          ocrError = (extractRes['message'] ??
                  'Could not extract marks from "$fileName". Try another photo or use Sample Data below.')
              .toString();
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        isUploading = false;
        ocrError =
            'Unable to scan marksheet right now. Check your connection or continue with Sample Data below.';
      });
    }
  }

  IconData _getSubjectIcon(String sub) {
    final lower = sub.toLowerCase();
    if (lower.contains('math')) return Icons.calculate_outlined;
    if (lower.contains('chem')) return Icons.biotech_outlined;
    if (lower.contains('phys')) return Icons.science_outlined;
    return Icons.menu_book_rounded;
  }

  void _finishToHome() {
    Navigator.of(context).pushAndRemoveUntil(
      FadeSlidePageRoute(
        page: HomeScreen(
          studentClass: selectedClass,
          studentName: nameController.text.trim().isNotEmpty
              ? nameController.text.trim()
              : 'Amit',
          avatarIndex: selectedAvatarIndex,
        ),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    AppLocale.of(context);

    final canPop = Navigator.of(context).canPop();
    final showBackButton =
        currentStep != OnboardingStep.marksheetUpload || canPop;

    return Scaffold(
      backgroundColor: AppColors.paper,
      body: LavenderWaveBackground(
        child: Column(
          children: [
            // ── Top Bar with Back Arrow and Step Progress ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (showBackButton)
                    IconButton(
                      icon: Icon(Icons.arrow_back_rounded, color: AppColors.textDark),
                      onPressed: () {
                        if (currentStep == OnboardingStep.planReveal) {
                          setState(() => currentStep = OnboardingStep.marksheetReview);
                        } else if (currentStep == OnboardingStep.marksheetReview) {
                          setState(() => currentStep = OnboardingStep.marksheetUpload);
                        } else if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        }
                      },
                    )
                  else
                    const SizedBox(width: 48),
                  StepProgressIndicator(
                    currentStep: _getStepNumber(),
                    totalSteps: 3,
                  ),
                  const SizedBox(width: 48), // balance back arrow
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.04, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(currentStep),
                    child: _buildCurrentStepContent(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  int _getStepNumber() {
    switch (currentStep) {
      case OnboardingStep.details:
      case OnboardingStep.marksheetUpload:
        return 1;
      case OnboardingStep.marksheetReview:
        return 2;
      case OnboardingStep.planReveal:
        return 3;
    }
  }

  Widget _buildCurrentStepContent() {
    switch (currentStep) {
      case OnboardingStep.details:
      case OnboardingStep.marksheetUpload:
        return _buildUploadMarksheetScreen();
      case OnboardingStep.marksheetReview:
        return _buildExtractedResultsScreen();
      case OnboardingStep.planReveal:
        return _buildPersonalizedRoadmapScreen();
    }
  }

  // ══════════════════════════════════════════════════════════════
  // Screen 5: Upload Your Marksheet
  // ══════════════════════════════════════════════════════════════
  Widget _buildUploadMarksheetScreen() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 8),

        // ── Title ──
        Text(
          tr(context, 'upload_marksheet_title'),
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 8),

        // ── Subtitle ──
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            tr(context, 'upload_marksheet_sub'),
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
              color: AppColors.textMuted,
              height: 1.4,
            ),
          ),
        ),
        const SizedBox(height: 32),

        // ── Dashed Upload Container ──
        GestureDetector(
          onTap: isUploading ? null : () => _pickFile(false, true), // choose file / pdf
          child: DottedBorder(
            options: RoundedRectDottedBorderOptions(
              color: AppColors.lavender.withOpacity(0.6),
              strokeWidth: 1.8,
              dashPattern: const [8, 5],
              radius: const Radius.circular(20),
            ),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 20),
              decoration: BoxDecoration(
                color: AppColors.lavenderSurface.withOpacity(0.7),
                borderRadius: BorderRadius.circular(20),
              ),
              child: isUploading
                  ? Column(
                      children: [
                        SizedBox(
                          width: 40,
                          height: 40,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: AppColors.primaryAction,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          tr(context, 'extracting_marksheet'),
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryText,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        // Upload Icon with purple circle
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: AppColors.lavender.withOpacity(0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Icon(
                              Icons.file_upload_outlined,
                              color: AppColors.primaryText,
                              size: 32,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        Text(
                          tr(context, 'upload_marksheet_btn'),
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryText,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '(PDF / JPG / PNG)',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
        if (ocrError != null) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: AppColors.errorBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline_rounded, size: 18, color: AppColors.errorText),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ocrError!,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: AppColors.errorText,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 24),

        // ── Two Buttons: Take Photo & Choose File ──
        Row(
          children: [
            Expanded(
              child: _buildSecondaryActionButton(
                icon: Icons.camera_alt_outlined,
                label: tr(context, 'take_photo'),
                onTap: isUploading ? () {} : () => _pickFile(true, false),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _buildSecondaryActionButton(
                icon: Icons.folder_open_rounded,
                label: tr(context, 'choose_file'),
                onTap: isUploading ? () {} : () => _pickFile(false, true),
              ),
            ),
          ],
        ),

        const SizedBox(height: 32),

        // ── Security Note ──
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_outline_rounded, size: 16, color: AppColors.textMuted),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                tr(context, 'data_secure_note'),
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.textMuted,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // Quick button to proceed directly with sample demo results
        TextButton(
          onPressed: () {
            setState(() => currentStep = OnboardingStep.marksheetReview);
          },
          child: Text(
            tr(context, 'continue_sample'),
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSecondaryActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 48,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.paperCard,
          side: BorderSide(color: AppColors.borderHighlight, width: 1.2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
        onPressed: onTap,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: AppColors.primaryText),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════
  // Screen 6: Extracted Results
  // ══════════════════════════════════════════════════════════════
  Widget _buildExtractedResultsScreen() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 8),

        // ── Title ──
        Text(
          tr(context, 'extracted_results'),
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 4),

        Text(
          tr(context, 'marksheet_processed'),
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            fontSize: 13.5,
            fontWeight: FontWeight.w400,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 22),

        // ── Results Table ──
        Container(
          decoration: BoxDecoration(
            color: AppColors.paperCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.rule, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: AppColors.deepLavender.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: [
              // Table Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: Text(
                        tr(context, 'subject_col'),
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 4,
                      child: Text(
                        tr(context, 'marks_obtained_col'),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        '%',
                        textAlign: TextAlign.right,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: AppColors.rule),

              // Subject Rows
              ...extractedMarks.map((m) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      // Subject name with icon
                      Expanded(
                        flex: 4,
                        child: Row(
                          children: [
                            Icon(m['icon'] as IconData, size: 18, color: AppColors.lavender),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                m['subject'] as String,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Marks Obtained (e.g. 72 / 100)
                      Expanded(
                        flex: 4,
                        child: Text(
                          '${m['obtained']} / ${m['total']}',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textDark,
                          ),
                        ),
                      ),
                      // Percentage badge
                      Expanded(
                        flex: 2,
                        child: Text(
                          '${m['percent']}%',
                          textAlign: TextAlign.right,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // ── Academic Insight (AI) Card ──
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.paperCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.rule, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: AppColors.deepLavender.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('✨', style: TextStyle(fontSize: 16)),
                  const SizedBox(width: 6),
                  Text(
                    tr(context, 'academic_insight'),
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Builder(
                builder: (_) {
                  final sorted = List<Map<String, dynamic>>.from(extractedMarks)
                    ..sort((a, b) =>
                        ((b['percent'] as num?) ?? 0).compareTo((a['percent'] as num?) ?? 0));
                  final strongest =
                      sorted.isNotEmpty ? sorted.first['subject'].toString() : 'Maths';
                  final weakest =
                      sorted.length > 1 ? sorted.last['subject'].toString() : strongest;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.successBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_circle_rounded, color: AppColors.successText, size: 14),
                            const SizedBox(width: 6),
                            Text(
                              'Strengths: $strongest',
                              style: GoogleFonts.poppins(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.successText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.errorBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.track_changes_rounded, color: AppColors.errorText, size: 14),
                            const SizedBox(width: 6),
                            Text(
                              'Focus: $weakest',
                              style: GoogleFonts.poppins(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.errorText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),

        // ── Action Button: Generate Study Plan → ──
        LavenderButton(
          label: tr(context, 'generate_study_plan'),
          onTap: () {
            setState(() => currentStep = OnboardingStep.planReveal);
          },
        ),
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════
  // Screen 7: Your Personalized Study Roadmap
  // ══════════════════════════════════════════════════════════════
  Widget _buildPersonalizedRoadmapScreen() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 4),

        // ── Header Icon & Title ──
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.lavenderTint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.track_changes_rounded,
                color: AppColors.primaryText,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                tr(context, 'roadmap_title'),
                style: GoogleFonts.poppins(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                  height: 1.25,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        Text(
          tr(context, 'roadmap_sub'),
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: AppColors.textMuted,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 22),

        // ── Roadmap Timeline (Phases 1, 2, 3) ──
        _buildRoadmapPhaseItem(
          phaseNumber: 'Phase 1: Build Basics',
          duration: '(7 days)',
          isFirst: true,
          isLast: false,
          topics: [
            'Vector & 3D Geometry',
            'Chemical Reactions',
            'Electricity',
          ],
        ),

        _buildRoadmapPhaseItem(
          phaseNumber: 'Phase 2: Practice & Strengthen',
          duration: '(10 days)',
          isFirst: false,
          isLast: false,
          topics: [
            'Previous Year Questions',
            'Mixed Practice Sets',
            'Concept Revision',
          ],
        ),

        _buildRoadmapPhaseItem(
          phaseNumber: 'Phase 3: Test & Improve',
          duration: '(5 days)',
          isFirst: false,
          isLast: true,
          topics: [
            'Full-Length Mock Tests',
            'Error Analysis',
            'Final Revision',
          ],
        ),

        const SizedBox(height: 24),

        // ── Start Learning Action Button ──
        LavenderButton(
          label: tr(context, 'start_learning'),
          onTap: _finishToHome,
        ),
      ],
    );
  }

  Widget _buildRoadmapPhaseItem({
    required String phaseNumber,
    required String duration,
    required List<String> topics,
    bool isFirst = false,
    bool isLast = false,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left Line & Dot Indicator
          Column(
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primaryAction,
                  border: Border.all(color: AppColors.lavenderTint, width: 3),
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2.5,
                    color: AppColors.borderHighlight,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),

          // Right Content Card
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          phaseNumber,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        duration,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.paperCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.rule, width: 1),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.deepLavender.withOpacity(0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: topics.map((t) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Container(
                                width: 5,
                                height: 5,
                                decoration: const BoxDecoration(
                                  color: AppColors.lavender,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  t,
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.textDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
