import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dotted_border/dotted_border.dart';

import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../models/mock_data.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/page_transitions.dart';
import '../widgets/three_d_icons.dart';
import '../services/auth_service.dart';
import 'home_screen.dart';

class _ManualMarkRow {
  final TextEditingController subjectCtrl;
  final TextEditingController obtainedCtrl;
  final TextEditingController totalCtrl;

  _ManualMarkRow({
    String subject = '',
    String obtained = '',
    String total = '100',
  })  : subjectCtrl = TextEditingController(text: subject),
        obtainedCtrl = TextEditingController(text: obtained),
        totalCtrl = TextEditingController(text: total);

  void dispose() {
    subjectCtrl.dispose();
    obtainedCtrl.dispose();
    totalCtrl.dispose();
  }
}

class StudentDetailsScreen extends StatefulWidget {
  final Map<String, dynamic>? initialUser;
  final bool startAtMarksheet;

  const StudentDetailsScreen({
    super.key,
    this.initialUser,
    this.startAtMarksheet = false,
  });

  @override
  State<StudentDetailsScreen> createState() => _StudentDetailsScreenState();
}

enum OnboardingStep { details, marksheetUpload, manualEntry, marksheetReview, planReveal }

class _StudentDetailsScreenState extends State<StudentDetailsScreen> {
  late OnboardingStep currentStep =
      widget.startAtMarksheet ? OnboardingStep.marksheetUpload : OnboardingStep.details;

  // Step 1: Student Profile Details
  final nameController = TextEditingController();
  final schoolController = TextEditingController();
  int selectedClass = 10;
  int selectedAvatarIndex = 0;
  String selectedBoard = 'CBSE';
  String selectedStream = 'Science (PCM)';
  List<String> selectedSubjects = ['Mathematics', 'Science', 'Social Science', 'English', 'Hindi'];
  bool isSavingProfile = false;
  String? profileError;

  static const List<String> _boards = ['CBSE', 'ICSE', 'State Board'];
  static const List<String> _streams = [
    'Science (PCM)',
    'Science (PCB)',
    'Commerce',
    'Humanities',
  ];

  // Step 2 & 3: Marksheet (Screen 5 & 6)
  bool isUploading = false;
  bool isSavingMarks = false;
  String? uploadedFileName;
  String? ocrError;
  String? saveError;
  List<String> ocrWarnings = [];
  String selectedTermLabel = 'Term 1';
  final List<String> _termLabels = const ['Term 1', 'Half-Yearly', 'Pre-Board', 'Annual'];
  final List<_ManualMarkRow> _manualRows = [];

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
      if (user['school'] != null) schoolController.text = user['school'].toString();
      if (user['student_class'] != null) {
        selectedClass = (user['student_class'] as num?)?.toInt() ?? 10;
      }
      if (user['avatar_index'] != null) {
        selectedAvatarIndex = (user['avatar_index'] as num?)?.toInt() ?? 0;
      }
      if (user['board'] != null && _boards.contains(user['board'].toString())) {
        selectedBoard = user['board'].toString();
      }
      if (user['stream'] != null && user['stream'].toString().trim().isNotEmpty) {
        final s = user['stream'].toString();
        selectedStream = _streams.contains(s) ? s : _streams.first;
      }
      final existingSubs = ((user['subjects'] as List?) ?? [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (existingSubs.isNotEmpty) {
        selectedSubjects = existingSubs;
      } else {
        selectedSubjects = _defaultSubjectsForClassAndStream(selectedClass, selectedStream);
      }
    } else {
      selectedSubjects = _defaultSubjectsForClassAndStream(selectedClass, selectedStream);
    }
    _seedDefaultManualRows();
  }

  List<String> _defaultSubjectsForClassAndStream(int cls, String stream) {
    if (cls == 10) {
      return ['Mathematics', 'Science', 'Social Science', 'English', 'Hindi'];
    }
    if (stream.contains('PCB')) {
      return ['Physics', 'Chemistry', 'Biology', 'English'];
    }
    if (stream.contains('Commerce')) {
      return ['Accountancy', 'Business Studies', 'Economics', 'English'];
    }
    if (stream.contains('Humanities')) {
      return ['History', 'Political Science', 'Economics', 'English'];
    }
    return ['Mathematics', 'Physics', 'Chemistry', 'English'];
  }

  Future<void> _saveStudentProfileAndContinue({bool skipMarksheet = false}) async {
    final trimmedName = nameController.text.trim();
    if (trimmedName.isEmpty) {
      setState(() => profileError = 'Please enter your name so Buddy knows you.');
      return;
    }

    setState(() {
      isSavingProfile = true;
      profileError = null;
    });

    final subjectsToSave = selectedSubjects.isNotEmpty
        ? selectedSubjects
        : _defaultSubjectsForClassAndStream(selectedClass, selectedStream);

    await AuthService.updateDetails(
      name: trimmedName,
      studentClass: selectedClass,
      board: selectedBoard,
      school: schoolController.text.trim().isNotEmpty ? schoolController.text.trim() : null,
      stream: selectedClass == 12 ? selectedStream : 'General',
      subjects: subjectsToSave,
      avatarIndex: selectedAvatarIndex,
    );

    if (!mounted) return;
    _seedDefaultManualRows();
    setState(() => isSavingProfile = false);

    if (skipMarksheet) {
      _finishToHome();
    } else {
      setState(() => currentStep = OnboardingStep.marksheetUpload);
    }
  }

  void _seedDefaultManualRows({bool fromExtracted = false}) {
    for (final r in _manualRows) {
      r.dispose();
    }
    _manualRows.clear();

    if (fromExtracted && extractedMarks.isNotEmpty) {
      for (final m in extractedMarks) {
        _manualRows.add(_ManualMarkRow(
          subject: (m['subject'] ?? '').toString(),
          obtained: (m['obtained'] ?? '').toString(),
          total: (m['total'] ?? 100).toString(),
        ));
      }
      return;
    }

    final defaults = selectedClass == 10
        ? ['Mathematics', 'Science', 'Social Science', 'English', 'Hindi']
        : ['Mathematics', 'Physics', 'Chemistry', 'English'];
    for (final sub in defaults) {
      _manualRows.add(_ManualMarkRow(subject: sub, obtained: '', total: '100'));
    }
  }

  List<String> _quickSubjectSuggestions() {
    if (selectedClass == 10) {
      return [
        'Mathematics', 'Science', 'Social Science', 'English',
        'Hindi', 'Computer Applications', 'Information Technology',
      ];
    }
    return [
      'Mathematics', 'Physics', 'Chemistry', 'Biology', 'English',
      'Computer Science', 'Accountancy', 'Business Studies', 'Economics',
      'History', 'Political Science', 'Geography',
    ];
  }

  @override
  void dispose() {
    nameController.dispose();
    schoolController.dispose();
    for (final r in _manualRows) {
      r.dispose();
    }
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

  /// Saves either manually entered or OCR-reviewed marks to the user's DB record
  /// via POST /api/v1/students/me/marksheet/save.
  Future<void> _saveMarksToDatabase({bool goToPlanReveal = true}) async {
    if (extractedMarks.isEmpty) {
      setState(() => saveError = 'Please add at least one subject with marks.');
      return;
    }

    setState(() {
      isSavingMarks = true;
      saveError = null;
    });

    double totalObt = 0;
    double totalMax = 0;
    final marksPayload = <Map<String, dynamic>>[];

    for (final m in extractedMarks) {
      final sub = (m['subject'] ?? '').toString().trim();
      final obt = (m['obtained'] as num?)?.toDouble() ?? 0.0;
      final tot = (m['total'] as num?)?.toDouble() ?? 100.0;
      if (sub.isEmpty || tot <= 0) continue;
      totalObt += obt;
      totalMax += tot;
      marksPayload.add({
        'subject': sub,
        'marks_obtained': obt,
        'total_marks': tot,
      });
    }

    if (marksPayload.isEmpty) {
      setState(() {
        isSavingMarks = false;
        saveError = 'Please enter valid subject names and marks.';
      });
      return;
    }

    final overallPct = totalMax > 0
        ? double.parse(((totalObt / totalMax) * 100).toStringAsFixed(1))
        : 0.0;

    final res = await AuthService.saveMarksheet({
      'marks': marksPayload,
      'percentage': overallPct,
      'detected_class': selectedClass,
      'detected_name': nameController.text.trim().isNotEmpty ? nameController.text.trim() : null,
      'term_label': selectedTermLabel,
    });

    if (!mounted) return;
    setState(() => isSavingMarks = false);

    if (res['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.deepLavender,
          content: Text(
            'Marks saved to your profile ($overallPct% • $selectedTermLabel)!',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
      setState(() {
        currentStep = goToPlanReveal ? OnboardingStep.planReveal : OnboardingStep.marksheetReview;
      });
    } else {
      setState(() {
        saveError = (res['message'] ?? 'Could not save marks to database. Please login or check backend.').toString();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.errorAction,
          content: Text(saveError!, style: const TextStyle(color: Colors.white)),
        ),
      );
    }
  }

  /// Validates manual input rows, updates `extractedMarks`, and saves to DB.
  Future<void> _submitManualMarks() async {
    final parsed = <Map<String, dynamic>>[];

    for (final row in _manualRows) {
      final sub = row.subjectCtrl.text.trim();
      final obtStr = row.obtainedCtrl.text.trim();
      final totStr = row.totalCtrl.text.trim();
      if (sub.isEmpty && obtStr.isEmpty) continue;

      if (sub.isEmpty) {
        setState(() => saveError = 'Please enter a subject name for every row with marks.');
        return;
      }
      final obt = double.tryParse(obtStr);
      final tot = double.tryParse(totStr.isEmpty ? '100' : totStr);
      if (obt == null || tot == null || tot <= 0 || obt < 0 || obt > tot) {
        setState(() => saveError = 'Invalid marks for "$sub". Obtained marks must be between 0 and $tot.');
        return;
      }
      final pct = ((obt / tot) * 100).round();
      parsed.add({
        'subject': sub,
        'icon': _getSubjectIcon(sub),
        'obtained': obt == obt.roundToDouble() ? obt.toInt() : obt,
        'total': tot == tot.roundToDouble() ? tot.toInt() : tot,
        'percent': pct,
      });
    }

    if (parsed.isEmpty) {
      setState(() => saveError = 'Please enter marks for at least one subject.');
      return;
    }

    setState(() {
      extractedMarks = parsed;
      saveError = null;
    });

    await _saveMarksToDatabase(goToPlanReveal: false);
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
        currentStep != OnboardingStep.details || canPop;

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
                        } else if (currentStep == OnboardingStep.marksheetReview ||
                            currentStep == OnboardingStep.manualEntry) {
                          setState(() => currentStep = OnboardingStep.marksheetUpload);
                        } else if (currentStep == OnboardingStep.marksheetUpload &&
                            !widget.startAtMarksheet) {
                          setState(() => currentStep = OnboardingStep.details);
                        } else if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        }
                      },
                    )
                  else
                    const SizedBox(width: 48),
                  StepProgressIndicator(
                    currentStep: _getStepNumber(),
                    totalSteps: widget.startAtMarksheet ? 3 : 4,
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
    if (widget.startAtMarksheet) {
      switch (currentStep) {
        case OnboardingStep.details:
        case OnboardingStep.marksheetUpload:
        case OnboardingStep.manualEntry:
          return 1;
        case OnboardingStep.marksheetReview:
          return 2;
        case OnboardingStep.planReveal:
          return 3;
      }
    }
    switch (currentStep) {
      case OnboardingStep.details:
        return 1;
      case OnboardingStep.marksheetUpload:
      case OnboardingStep.manualEntry:
        return 2;
      case OnboardingStep.marksheetReview:
        return 3;
      case OnboardingStep.planReveal:
        return 4;
    }
  }

  Widget _buildCurrentStepContent() {
    switch (currentStep) {
      case OnboardingStep.details:
        return _buildStudentProfileStep();
      case OnboardingStep.marksheetUpload:
        return _buildUploadMarksheetScreen();
      case OnboardingStep.manualEntry:
        return _buildManualMarksEntryScreen();
      case OnboardingStep.marksheetReview:
        return _buildExtractedResultsScreen();
      case OnboardingStep.planReveal:
        return _buildPersonalizedRoadmapScreen();
    }
  }

  // ══════════════════════════════════════════════════════════════
  // Step 1: Complete Student Profile (Shared directly with AI Buddy)
  // ══════════════════════════════════════════════════════════════
  Widget _buildStudentProfileStep() {
    final availableSubjects = _quickSubjectSuggestions();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Text(
          'Create Your Student Profile',
          style: GoogleFonts.poppins(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Buddy will remember your class, board, stream & subjects automatically — so you never have to repeat them!',
          style: GoogleFonts.inter(
            fontSize: 13,
            color: AppColors.textMuted,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 20),

        // Avatar Picker
        Text(
          tr(context, 'pick_avatar'),
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 58,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: avatarOptions.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final a = avatarOptions[i];
              final isSel = selectedAvatarIndex == i;
              return GestureDetector(
                onTap: () => setState(() => selectedAvatarIndex = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: a.gradient),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSel ? AppColors.primaryAction : Colors.transparent,
                      width: 3,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Icon(a.icon, color: Colors.white, size: 22),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 18),

        // Full Name
        TextField(
          controller: nameController,
          style: GoogleFonts.inter(fontSize: 14.5, color: AppColors.textDark),
          decoration: InputDecoration(
            labelText: 'Full Name',
            hintText: tr(context, 'full_name_hint'),
            prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
          ),
        ),
        const SizedBox(height: 16),

        // Class 10 / Class 12 selector
        Text(
          tr(context, 'which_class'),
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [10, 12].map((c) {
            final sel = selectedClass == c;
            return Expanded(
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    selectedClass = c;
                    selectedSubjects = _defaultSubjectsForClassAndStream(c, selectedStream);
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: EdgeInsets.only(right: c == 10 ? 12 : 0),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: sel ? AppColors.primaryAction : AppColors.paperCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: sel ? AppColors.primaryAction : AppColors.rule,
                    ),
                  ),
                  child: Text(
                    c == 10 ? tr(context, 'class_10_title') : tr(context, 'class_12_title'),
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: sel ? Colors.white : AppColors.textDark,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),

        // Board selector
        Text(
          'Education Board',
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _boards.map((b) {
            final sel = selectedBoard == b;
            return ChoiceChip(
              label: Text(b),
              selected: sel,
              selectedColor: AppColors.primaryAction,
              labelStyle: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: sel ? Colors.white : AppColors.textDark,
              ),
              onSelected: (_) => setState(() => selectedBoard = b),
            );
          }).toList(),
        ),

        // Stream selector for Class 12
        if (selectedClass == 12) ...[
          const SizedBox(height: 16),
          Text(
            'Stream',
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _streams.map((st) {
              final sel = selectedStream == st;
              return ChoiceChip(
                label: Text(st),
                selected: sel,
                selectedColor: AppColors.primaryAction,
                labelStyle: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: sel ? Colors.white : AppColors.textDark,
                ),
                onSelected: (_) {
                  setState(() {
                    selectedStream = st;
                    selectedSubjects = _defaultSubjectsForClassAndStream(12, st);
                  });
                },
              );
            }).toList(),
          ),
        ],

        const SizedBox(height: 16),
        TextField(
          controller: schoolController,
          style: GoogleFonts.inter(fontSize: 14, color: AppColors.textDark),
          decoration: const InputDecoration(
            labelText: 'School Name (Optional)',
            hintText: 'e.g. Delhi Public School',
            prefixIcon: Icon(Icons.school_outlined, size: 20),
          ),
        ),

        const SizedBox(height: 16),
        Text(
          'Your Subjects',
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: availableSubjects.map((sub) {
            final sel = selectedSubjects.contains(sub);
            return FilterChip(
              label: Text(sub),
              selected: sel,
              selectedColor: AppColors.lavenderSoft,
              checkmarkColor: AppColors.deepLavender,
              labelStyle: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: sel ? FontWeight.w600 : FontWeight.w500,
                color: AppColors.textDark,
              ),
              onSelected: (v) {
                setState(() {
                  if (v && !selectedSubjects.contains(sub)) {
                    selectedSubjects.add(sub);
                  } else if (!v && selectedSubjects.length > 1) {
                    selectedSubjects.remove(sub);
                  }
                });
              },
            );
          }).toList(),
        ),

        if (profileError != null) ...[
          const SizedBox(height: 12),
          Text(
            profileError!,
            style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.errorText),
          ),
        ],

        const SizedBox(height: 24),
        isSavingProfile
            ? Center(child: CircularProgressIndicator(color: AppColors.primaryAction))
            : LavenderButton(
                label: 'Save Profile & Continue',
                height: 52,
                onTap: () => _saveStudentProfileAndContinue(skipMarksheet: false),
              ),
        const SizedBox(height: 10),
        Center(
          child: TextButton(
            onPressed: isSavingProfile
                ? null
                : () => _saveStudentProfileAndContinue(skipMarksheet: true),
            child: Text(
              'Save Profile & Go to Dashboard →',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryText,
              ),
            ),
          ),
        ),
      ],
    );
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

        const SizedBox(height: 14),

        // ── Enter Marks Manually Button ──
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryAction,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: isUploading
                ? null
                : () {
                    setState(() {
                      saveError = null;
                      if (_manualRows.isEmpty) {
                        _seedDefaultManualRows();
                      }
                      currentStep = OnboardingStep.manualEntry;
                    });
                  },
            icon: const Icon(Icons.edit_note_rounded, size: 22),
            label: Text(
              'Enter Marks Manually',
              style: GoogleFonts.poppins(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),

        const SizedBox(height: 24),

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
  // Screen 5B: Enter Subject Marks Manually (Saves to User DB)
  // ══════════════════════════════════════════════════════════════
  Widget _buildManualMarksEntryScreen() {
    double liveObt = 0;
    double liveMax = 0;
    int validCount = 0;
    for (final r in _manualRows) {
      final o = double.tryParse(r.obtainedCtrl.text.trim());
      final t = double.tryParse(r.totalCtrl.text.trim().isEmpty ? '100' : r.totalCtrl.text.trim());
      if (r.subjectCtrl.text.trim().isNotEmpty && o != null && t != null && t > 0 && o >= 0 && o <= t) {
        liveObt += o;
        liveMax += t;
        validCount++;
      }
    }
    final livePct = liveMax > 0 ? (liveObt / liveMax) * 100 : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Text(
            'Enter Marks Manually',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            'Add your Class $selectedClass subjects & marks to save directly in your profile.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.textMuted,
              height: 1.4,
            ),
          ),
        ),
        const SizedBox(height: 18),

        Text(
          'Exam / Term',
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _termLabels.map((term) {
            final active = selectedTermLabel == term;
            return ChoiceChip(
              label: Text(term),
              selected: active,
              selectedColor: AppColors.primaryAction,
              labelStyle: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: active ? Colors.white : AppColors.textDark,
              ),
              onSelected: (_) => setState(() => selectedTermLabel = term),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),

        // Live Percentage Preview Banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.lavenderTint,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderHighlight),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Live Aggregate ($validCount subjects)',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                  Text(
                    '${liveObt.toStringAsFixed(liveObt == liveObt.roundToDouble() ? 0 : 1)} / ${liveMax.toStringAsFixed(0)} Marks',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                ],
              ),
              Text(
                '${livePct.toStringAsFixed(1)}%',
                style: GoogleFonts.poppins(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryText,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Editable Subject Rows
        ...List.generate(_manualRows.length, (i) {
          final row = _manualRows[i];
          final o = double.tryParse(row.obtainedCtrl.text.trim());
          final t = double.tryParse(row.totalCtrl.text.trim().isEmpty ? '100' : row.totalCtrl.text.trim());
          final pctText = (o != null && t != null && t > 0 && o >= 0 && o <= t)
              ? '${((o / t) * 100).round()}%'
              : '--';

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.paperCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.rule),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: TextField(
                        controller: row.subjectCtrl,
                        onChanged: (_) => setState(() {}),
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textDark,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Subject',
                          hintText: 'e.g. Physics',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: row.obtainedCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                        onChanged: (_) => setState(() {}),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryText,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Marks',
                          hintText: '85',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: row.totalCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        onChanged: (_) => setState(() {}),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Out of',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove Subject',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.close_rounded, size: 18, color: AppColors.textMuted),
                      onPressed: _manualRows.length <= 1
                          ? null
                          : () {
                              setState(() {
                                final removed = _manualRows.removeAt(i);
                                removed.dispose();
                              });
                            },
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'Score: $pctText',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryText,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),

        // Add Subject Button + Quick Subject Chips
        Row(
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryText,
                side: BorderSide(color: AppColors.borderHighlight),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                setState(() {
                  _manualRows.add(_ManualMarkRow(subject: '', obtained: '', total: '100'));
                });
              },
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Subject'),
            ),
          ],
        ),
        const SizedBox(height: 10),

        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: _quickSubjectSuggestions()
              .where((s) => !_manualRows.any((r) => r.subjectCtrl.text.trim().toLowerCase() == s.toLowerCase()))
              .take(6)
              .map(
                (s) => ActionChip(
                  label: Text('+ $s', style: GoogleFonts.inter(fontSize: 11.5)),
                  backgroundColor: AppColors.paperCard,
                  side: BorderSide(color: AppColors.rule),
                  onPressed: () {
                    setState(() {
                      _manualRows.add(_ManualMarkRow(subject: s, obtained: '', total: '100'));
                    });
                  },
                ),
              )
              .toList(),
        ),

        if (saveError != null) ...[
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.errorBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              saveError!,
              style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.errorText),
            ),
          ),
        ],

        const SizedBox(height: 22),

        LavenderButton(
          label: isSavingMarks ? 'Saving Marks to Profile...' : 'Save Marks & Review →',
          showArrow: !isSavingMarks,
          onTap: () {
            if (!isSavingMarks) {
              _submitManualMarks();
            }
          },
        ),
      ],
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
                  ThreeDIconBadge.sparkle(size: 26),
                  const SizedBox(width: 8),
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
        const SizedBox(height: 18),

        if (saveError != null) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: AppColors.errorBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              saveError!,
              style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.errorText),
            ),
          ),
        ],

        // ── Edit / Add Marks Manually Button ──
        SizedBox(
          width: double.infinity,
          height: 46,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primaryText,
              side: BorderSide(color: AppColors.borderHighlight),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: isSavingMarks
                ? null
                : () {
                    setState(() {
                      saveError = null;
                      _seedDefaultManualRows(fromExtracted: true);
                      currentStep = OnboardingStep.manualEntry;
                    });
                  },
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: Text(
              'Edit / Add Subjects Manually',
              style: GoogleFonts.poppins(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // ── Action Button: Save to DB & Generate Study Plan → ──
        LavenderButton(
          label: isSavingMarks ? 'Saving to Profile...' : tr(context, 'generate_study_plan'),
          showArrow: !isSavingMarks,
          onTap: () {
            if (!isSavingMarks) {
              _saveMarksToDatabase(goToPlanReveal: true);
            }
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
