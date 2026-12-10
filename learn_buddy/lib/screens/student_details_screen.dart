import 'dart:math';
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
import '../widgets/student_avatar.dart';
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
  final prevPercentageController = TextEditingController();
  final customSubjectController = TextEditingController();
  final customSubjectFocusNode = FocusNode();
  int selectedClass = 10;
  int selectedAvatarIndex = 0;
  String selectedBoard = 'CBSE';
  String selectedStream = 'Science (PCM)';
  List<String> selectedSubjects = ['Mathematics', 'Science', 'Social Science', 'English', 'Hindi'];
  final List<String> customSubjects = [];
  bool showCustomSubjectInput = false;
  String? customSubjectError;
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

  // Personalized Study Roadmap (backend study_plan with curated fallback templates)
  Map<String, dynamic>? _backendStudyPlan;
  Map<String, dynamic>? _activeRoadmap;
  int _lastRoadmapIndex = -1;

  static const List<Map<String, dynamic>> _class10RoadmapPool = [
    {
      'tag': 'Concept Mastery Sprint',
      'phases': [
        {
          'title': 'Phase 1: Core Foundations',
          'duration': '(7 days)',
          'topics': ['Real Numbers & Polynomials', 'Chemical Reactions & Equations', 'Light: Reflection & Refraction'],
        },
        {
          'title': 'Phase 2: Application & PYQs',
          'duration': '(10 days)',
          'topics': ['Pair of Linear Equations Drill', 'NCERT Exemplar & Board PYQs', 'Life Processes Diagram Mastery'],
        },
        {
          'title': 'Phase 3: Board Readiness',
          'duration': '(5 days)',
          'topics': ['Timed 3-Hour Sample Papers', 'Weak-Chapter Error Log', 'Formula & Map Rapid Review'],
        },
      ],
    },
    {
      'tag': 'High-Weightage Board Boost',
      'phases': [
        {
          'title': 'Phase 1: Scoring Chapters First',
          'duration': '(8 days)',
          'topics': ['Quadratic Equations & AP', 'Electricity & Circuit Numericals', 'Acids, Bases and Salts'],
        },
        {
          'title': 'Phase 2: Deep Practice Sets',
          'duration': '(9 days)',
          'topics': ['Trigonometry Identities Drill', 'Nationalism in India & Europe', 'Case-Based & Assertion Questions'],
        },
        {
          'title': 'Phase 3: Exam Simulation',
          'duration': '(6 days)',
          'topics': ['Full-Length Mock Tests', 'Step-Marking Presentation Check', 'Final 48-Hour Quick Notes'],
        },
      ],
    },
    {
      'tag': 'Balanced Daily Momentum',
      'phases': [
        {
          'title': 'Phase 1: Rebuild Key Basics',
          'duration': '(6 days)',
          'topics': ['Triangles & Coordinate Geometry', 'Metals and Non-Metals', 'Control & Coordination'],
        },
        {
          'title': 'Phase 2: Mixed Subject Drills',
          'duration': '(11 days)',
          'topics': ['Daily 20-MCQ Speed Rounds', 'Carbon & Its Compounds Mechanisms', 'English Grammar & Writing Formats'],
        },
        {
          'title': 'Phase 3: Accuracy Polish',
          'duration': '(5 days)',
          'topics': ['Section-Wise Timed Drills', 'Mistake Notebook Revision', 'Oral Viva Self-Testing'],
        },
      ],
    },
    {
      'tag': 'Numerical & Diagram Ace',
      'phases': [
        {
          'title': 'Phase 1: Visual & Formula Core',
          'duration': '(7 days)',
          'topics': ['Surface Areas & Volumes', 'Magnetic Effects of Current', 'Human Eye & Colourful World'],
        },
        {
          'title': 'Phase 2: Problem Solving Lab',
          'duration': '(10 days)',
          'topics': ['Heredity & Reproduction Diagrams', 'Last 5 Years CBSE/State Papers', 'Statistics & Probability Speed Sets'],
        },
        {
          'title': 'Phase 3: Score Maximization',
          'duration': '(6 days)',
          'topics': ['Two Full Board Mock Exams', 'Time-Per-Mark Optimization', 'High-Yield One-Page Summaries'],
        },
      ],
    },
    {
      'tag': 'NCERT Line-by-Line Track',
      'phases': [
        {
          'title': 'Phase 1: Textbook Clarity',
          'duration': '(8 days)',
          'topics': ['Circles & Geometric Proofs', 'NCERT In-Text & Back Exercises', 'Resources & Development Notes'],
        },
        {
          'title': 'Phase 2: Active Recall Practice',
          'duration': '(8 days)',
          'topics': ['Flashcard Formula Drills', 'Chemical Equation Balancing Sprint', 'Civics Power Sharing & Federalism'],
        },
        {
          'title': 'Phase 3: Final Exam Sprint',
          'duration': '(6 days)',
          'topics': ['Pre-Board Difficulty Mocks', 'Common Trap Questions Audit', 'Calm Revision & Sleep Routine'],
        },
      ],
    },
    {
      'tag': 'Weak-to-Strong Turnaround',
      'phases': [
        {
          'title': 'Phase 1: Bridge Concept Gaps',
          'duration': '(9 days)',
          'topics': ['Trigonometry Applications (Heights)', 'Ray Diagrams & Mirror Formula', 'Economics: Sectors & Money'],
        },
        {
          'title': 'Phase 2: Confidence Builders',
          'duration': '(9 days)',
          'topics': ['Topic-Wise Mini Quizzes', 'Step-by-Step Numerical Practice', 'Map Work & Timeline Anchors'],
        },
        {
          'title': 'Phase 3: Peak Performance',
          'duration': '(5 days)',
          'topics': ['Full-Syllabus Mock Assessment', 'Red-Zone Topic Quick Fix', 'Exam-Day Strategy Checklist'],
        },
      ],
    },
    {
      'tag': '95+ Topper Precision Plan',
      'phases': [
        {
          'title': 'Phase 1: High-Order Concepts',
          'duration': '(7 days)',
          'topics': ['HOTS Algebra & Geometry Problems', 'Competency-Based Science Cases', 'Literature Extract Analysis'],
        },
        {
          'title': 'Phase 2: Speed & Precision',
          'duration': '(10 days)',
          'topics': ['Topper Answer-Sheet Structuring', 'Zero-Silly-Mistake Numerical Sets', 'Social Science 5-Mark Bullet Practice'],
        },
        {
          'title': 'Phase 3: Distinction Polish',
          'duration': '(6 days)',
          'topics': ['Strict 180-Min Mock Runs', 'Keyword Highlighting Review', 'Rapid Formula & Definition Recall'],
        },
      ],
    },
    {
      'tag': 'Smart Revision Blueprint',
      'phases': [
        {
          'title': 'Phase 1: Quick Concept Refresh',
          'duration': '(6 days)',
          'topics': ['Polynomials & Factorisation', 'Life Processes & Our Environment', 'Print Culture & Modern World'],
        },
        {
          'title': 'Phase 2: Targeted Practice',
          'duration': '(10 days)',
          'topics': ['Daily 45-Min Mixed Worksheets', 'Ohm\'s Law & Power Numericals', 'Unseen Passage & Letter Practice'],
        },
        {
          'title': 'Phase 3: Test & Lock-In',
          'duration': '(5 days)',
          'topics': ['Board Pattern Full Tests', 'Wrong-Answer Re-Solve Cycle', 'Final Formula Flash Review'],
        },
      ],
    },
    {
      'tag': 'Active Recall & Viva Plan',
      'phases': [
        {
          'title': 'Phase 1: Teach-Back Basics',
          'duration': '(7 days)',
          'topics': ['Arithmetic Progressions', 'Carbon Compounds & Functional Groups', 'How Do Organisms Reproduce'],
        },
        {
          'title': 'Phase 2: Oral Viva + Written Drill',
          'duration': '(9 days)',
          'topics': ['5-Min Voice Viva Per Chapter', 'Board PYQ Long Answers', 'Geography Agriculture & Minerals'],
        },
        {
          'title': 'Phase 3: Exam Simulation',
          'duration': '(6 days)',
          'topics': ['3 Full Mock Papers', 'Marking Scheme Self-Grading', 'Light Pre-Exam Recap'],
        },
      ],
    },
    {
      'tag': 'Structured 3-Week Accelerator',
      'phases': [
        {
          'title': 'Phase 1: Foundation Lock',
          'duration': '(7 days)',
          'topics': ['Linear & Quadratic Equations', 'Light & Electricity Core Laws', 'Globalisation & Indian Economy'],
        },
        {
          'title': 'Phase 2: Mastery Workouts',
          'duration': '(9 days)',
          'topics': ['Chapter-End Graded Tests', 'Balanced Chemical Equations Bank', 'Hindi/English Grammar Accuracy'],
        },
        {
          'title': 'Phase 3: Final Lap',
          'duration': '(5 days)',
          'topics': ['Full Sample Paper Marathon', 'Error Pattern Cleanup', 'Confidence & Formula Sheet Review'],
        },
      ],
    },
  ];

  static const List<Map<String, dynamic>> _class12RoadmapPool = [
    {
      'tag': 'Board + Entrance Dual Track',
      'phases': [
        {
          'title': 'Phase 1: High-Weightage Core',
          'duration': '(7 days)',
          'topics': ['Electrostatics & Current Electricity', 'Matrices, Determinants & Calculus', 'Solutions & Electrochemistry'],
        },
        {
          'title': 'Phase 2: Derivations & PYQs',
          'duration': '(10 days)',
          'topics': ['10-Year Board Derivations Bank', 'Organic Name Reactions Drill', 'Timed Numerical Problem Sets'],
        },
        {
          'title': 'Phase 3: Full Exam Simulation',
          'duration': '(6 days)',
          'topics': ['3-Hour Board Mock Papers', 'Error & Step-Marking Audit', 'Formula Sheet Final Revision'],
        },
      ],
    },
    {
      'tag': 'Calculus & Concept Power Plan',
      'phases': [
        {
          'title': 'Phase 1: Build Analytical Base',
          'duration': '(8 days)',
          'topics': ['Continuity, Differentiability & Integrals', 'Ray & Wave Optics Fundamentals', 'Chemical Kinetics & d-Block'],
        },
        {
          'title': 'Phase 2: Multi-Concept Practice',
          'duration': '(9 days)',
          'topics': ['Case-Study & Competency Sets', 'NCERT Exemplar Solved Drills', 'Vector & 3D Geometry Sprint'],
        },
        {
          'title': 'Phase 3: Test & Sharpen',
          'duration': '(5 days)',
          'topics': ['Full-Syllabus Mock Tests', 'Weak-Unit Rapid Patching', 'Pre-Exam Quick Recall'],
        },
      ],
    },
    {
      'tag': '95+ Distinction Blueprint',
      'phases': [
        {
          'title': 'Phase 1: Precision Foundations',
          'duration': '(7 days)',
          'topics': ['Differential Equations & Probability', 'Magnetism & Electromagnetic Induction', 'Coordination Compounds Mastery'],
        },
        {
          'title': 'Phase 2: Topper Writing Drills',
          'duration': '(10 days)',
          'topics': ['5-Mark Long-Answer Structuring', 'Aldehydes, Ketones & Amines Mechanisms', 'Previous Year Paper Marathon'],
        },
        {
          'title': 'Phase 3: Peak Exam Polish',
          'duration': '(6 days)',
          'topics': ['Strict Timed Sample Papers', 'Zero-Calculation-Error Review', 'One-Page Chapter Mind Maps'],
        },
      ],
    },
    {
      'tag': 'Smart Subject Rotation Plan',
      'phases': [
        {
          'title': 'Phase 1: Core Unit Reset',
          'duration': '(7 days)',
          'topics': ['Core Theory & Definitions Lock', 'High-Yield Formulas & Graphs', 'NCERT Solved Examples Pass'],
        },
        {
          'title': 'Phase 2: Intensive Problem Solving',
          'duration': '(10 days)',
          'topics': ['Daily Timed Mixed Practice', 'Board Marking-Scheme Answers', 'Chapter-Wise Speed Quizzes'],
        },
        {
          'title': 'Phase 3: Mock & Refine',
          'duration': '(5 days)',
          'topics': ['2 Full Board Mock Papers', 'Mistake Log Re-Attempts', 'Final Summary Flashcards'],
        },
      ],
    },
    {
      'tag': 'NCERT Mastery & Recall Track',
      'phases': [
        {
          'title': 'Phase 1: Line-by-Line Clarity',
          'duration': '(8 days)',
          'topics': ['Semiconductors & Dual Nature', 'Biomolecules & Haloalkanes', 'Relations, Functions & ITF'],
        },
        {
          'title': 'Phase 2: Application & Viva',
          'duration': '(9 days)',
          'topics': ['Assertion-Reasoning Mastery', 'Voice Oral Viva Concept Check', 'Previous 7-Year Board Questions'],
        },
        {
          'title': 'Phase 3: Final Exam Lock',
          'duration': '(5 days)',
          'topics': ['Full Sample Paper Runs', 'Time Management Calibration', 'Calm Formula & Key Terms Recap'],
        },
      ],
    },
    {
      'tag': 'Weak-Area Turnaround Sprint',
      'phases': [
        {
          'title': 'Phase 1: Fix Tough Units First',
          'duration': '(9 days)',
          'topics': ['Step-by-Step Concept Breakdown', 'High-Frequency Numerical Templates', 'Core Diagram & Graph Practice'],
        },
        {
          'title': 'Phase 2: Confidence Stacking',
          'duration': '(9 days)',
          'topics': ['Graded Easy-to-Hard Sets', 'Important Board Derivations', 'Short-Answer Precision Drills'],
        },
        {
          'title': 'Phase 3: Ready for Boards',
          'duration': '(5 days)',
          'topics': ['Full-Length Mock Evaluation', 'Targeted Error Elimination', 'Final High-Yield Sheet'],
        },
      ],
    },
    {
      'tag': 'Stream-Focused Mastery Plan',
      'phases': [
        {
          'title': 'Phase 1: Syllabus Anchors',
          'duration': '(7 days)',
          'topics': ['High-Weightage Chapters Deep Dive', 'Core Case Studies & Applications', 'Standard Numericals & Formats'],
        },
        {
          'title': 'Phase 2: Board Pattern Drills',
          'duration': '(10 days)',
          'topics': ['Section-Wise Timed Practice', 'Previous 5-Year Board Archive', 'Concept Cross-Questioning'],
        },
        {
          'title': 'Phase 3: Score Booster',
          'duration': '(6 days)',
          'topics': ['Full-Length Mock Tests', 'Presentation & Keyword Audit', 'Rapid Last-Week Revision'],
        },
      ],
    },
    {
      'tag': 'Fast-Track 21-Day Accelerator',
      'phases': [
        {
          'title': 'Phase 1: Essential Core',
          'duration': '(6 days)',
          'topics': ['Must-Know Laws & Theorems', 'Core Formulas & Exceptions', 'Solved Textbook Walkthrough'],
        },
        {
          'title': 'Phase 2: Heavy Practice Block',
          'duration': '(10 days)',
          'topics': ['Mixed Chapter Worksheets', 'Most Repeated Board Questions', 'Timed MCQ & Short-Answer Sets'],
        },
        {
          'title': 'Phase 3: Exam Dress Rehearsal',
          'duration': '(5 days)',
          'topics': ['Back-to-Back Sample Papers', 'Error Pattern Repair', 'Final Confidence Revision'],
        },
      ],
    },
    {
      'tag': 'Active Practice & Speed Plan',
      'phases': [
        {
          'title': 'Phase 1: Conceptual Clarity',
          'duration': '(7 days)',
          'topics': ['Key Principles & Real-Life Cases', 'Important Derivations & Proofs', 'Summary Tables & Comparisons'],
        },
        {
          'title': 'Phase 2: Timed Accuracy Sets',
          'duration': '(10 days)',
          'topics': ['Daily 30-Min Timed Sprints', 'Board PYQ Stepwise Solutions', 'Oral Viva Self-Explanations'],
        },
        {
          'title': 'Phase 3: Test & Consolidate',
          'duration': '(5 days)',
          'topics': ['Full Board Mock Assessment', 'Tough-Question Re-Solve', 'Cheat-Sheet Rapid Scan'],
        },
      ],
    },
    {
      'tag': 'Deep Focus Board Strategy',
      'phases': [
        {
          'title': 'Phase 1: Build Strong Pillars',
          'duration': '(8 days)',
          'topics': ['High-Marks Core Chapters', 'Formula & Definition Bank', 'Structured Concept Notes'],
        },
        {
          'title': 'Phase 2: Exam-Level Practice',
          'duration': '(9 days)',
          'topics': ['Competency & Case-Based Drills', 'Past Board Papers with Timer', 'Weak Topic Micro-Sessions'],
        },
        {
          'title': 'Phase 3: Final Polish',
          'duration': '(5 days)',
          'topics': ['Full-Length Mock Simulation', 'Error Review & Quick Fixes', 'Final 2-Day Light Revision'],
        },
      ],
    },
  ];

  Map<String, dynamic> _roadmapFromBackendPlan(Map<String, dynamic> plan) {
    final headline = (plan['headline'] ?? 'AI Study Roadmap').toString();
    final targetHours = (plan['daily_target_hours'] ?? 4).toString();
    final strategy = (plan['strategy'] ?? '').toString().trim();
    final prioritySubjects = ((plan['priority_focus_subjects'] as List?) ?? [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final scheduleItems = ((plan['daily_schedule'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => '${e['time'] ?? ''}: ${e['activity'] ?? ''}'.trim())
        .where((e) => e.isNotEmpty && e != ':')
        .toList();

    final phase1Topics = <String>[
      ...prioritySubjects.take(3).map((s) => '$s: Core Focus & Weak-Topic Revision'),
      if (strategy.isNotEmpty) strategy,
    ];
    if (phase1Topics.isEmpty) {
      phase1Topics.add('Core Concept Mastery across your enrolled subjects');
    }

    final phase2Topics = scheduleItems.isNotEmpty
        ? scheduleItems.take(4).toList()
        : <String>['Daily $targetHours-hour structured study & active recall routine'];

    final practiceSubjects = selectedSubjects.take(2).join(', ');
    final phase3Topics = <String>[
      'Timed NCERT + PYQ Drills${practiceSubjects.isNotEmpty ? ' ($practiceSubjects)' : ''}',
      'AI Flashcards, Cheat Sheets & Voice Mentor Check-ins',
      'Weekly Mock Test Simulation & Mistake Log Review',
    ];

    return {
      'tag': headline,
      'phases': [
        {
          'title': 'Phase 1: Priority Focus',
          'duration': '($targetHours hrs/day)',
          'topics': phase1Topics,
        },
        {
          'title': 'Phase 2: Daily AI Schedule',
          'duration': '(Daily Routine)',
          'topics': phase2Topics,
        },
        {
          'title': 'Phase 3: Board Exam Readiness',
          'duration': '(Weekly)',
          'topics': phase3Topics,
        },
      ],
    };
  }

  Map<String, dynamic> _pickRandomRoadmap() {
    final pool = selectedClass == 12 ? _class12RoadmapPool : _class10RoadmapPool;
    final rng = Random();
    int idx = rng.nextInt(pool.length);
    if (pool.length > 1 && idx == _lastRoadmapIndex) {
      idx = (idx + 1 + rng.nextInt(pool.length - 1)) % pool.length;
    }
    _lastRoadmapIndex = idx;

    final base = pool[idx];
    final basePhases = (base['phases'] as List).cast<Map<String, dynamic>>();

    // Dynamically personalize Phase 1 with the student's weakest extracted subject or enrolled subject
    String? prioritySubject;
    if (extractedMarks.isNotEmpty) {
      final sorted = List<Map<String, dynamic>>.from(extractedMarks)
        ..sort((a, b) =>
            ((a['percent'] as num?) ?? 100).compareTo((b['percent'] as num?) ?? 100));
      prioritySubject = sorted.first['subject']?.toString().trim();
    } else if (selectedSubjects.isNotEmpty) {
      prioritySubject = selectedSubjects.first;
    }

    final phases = <Map<String, dynamic>>[];
    for (int i = 0; i < basePhases.length; i++) {
      final p = basePhases[i];
      final topics = List<String>.from(p['topics'] as List);
      if (i == 0 && prioritySubject != null && prioritySubject.isNotEmpty) {
        final alreadyMentions = topics.any(
          (t) => t.toLowerCase().contains(prioritySubject!.toLowerCase()),
        );
        if (!alreadyMentions) {
          topics[0] = '$prioritySubject: Core Focus & Doubt Clearing';
        }
      }
      phases.add({
        'title': p['title'],
        'duration': p['duration'],
        'topics': topics,
      });
    }

    return {
      'tag': base['tag'],
      'phases': phases,
    };
  }

  @override
  void initState() {
    super.initState();
    final user = widget.initialUser ?? AuthService.currentUser;
    if (user != null) {
      if (user['name'] != null) nameController.text = user['name'].toString();
      if (user['school'] != null) schoolController.text = user['school'].toString();
      final existingPct = user['previous_class_percentage'] ??
          (user['marksheet_data'] is Map ? user['marksheet_data']['percentage'] : null);
      if (existingPct is num) {
        prevPercentageController.text = existingPct % 1 == 0
            ? existingPct.toInt().toString()
            : existingPct.toStringAsFixed(1);
      }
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
        final presetsLower =
            _quickSubjectSuggestions().map((s) => s.toLowerCase()).toSet();
        for (final sub in existingSubs) {
          if (!presetsLower.contains(sub.toLowerCase()) &&
              !customSubjects.any((c) => c.toLowerCase() == sub.toLowerCase())) {
            customSubjects.add(sub);
          }
        }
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
      return ['History', 'Political Science', 'Geography', 'Economics', 'English'];
    }
    return ['Mathematics', 'Physics', 'Chemistry', 'English'];
  }

  Future<void> _saveStudentProfileAndContinue({bool skipMarksheet = false}) async {
    final trimmedName = nameController.text.trim();
    if (trimmedName.isEmpty) {
      setState(() => profileError = 'Please enter your name so Buddy knows you.');
      return;
    }

    if (customSubjectController.text.trim().isNotEmpty) {
      _addCustomSubject(silentIfDuplicate: true);
    }

    double? parsedPrevPct;
    final rawPct = prevPercentageController.text.trim();
    if (rawPct.isNotEmpty) {
      parsedPrevPct = double.tryParse(rawPct);
      if (parsedPrevPct == null || parsedPrevPct < 0 || parsedPrevPct > 100) {
        setState(() {
          profileError =
              'Please enter a valid previous class percentage between 0 and 100.';
        });
        return;
      }
      parsedPrevPct = double.parse(parsedPrevPct.toStringAsFixed(2));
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
      previousClassPercentage: parsedPrevPct,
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

    final defaults = selectedSubjects.isNotEmpty
        ? selectedSubjects
        : _defaultSubjectsForClassAndStream(selectedClass, selectedStream);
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

  List<String> _allAvailableSubjects() {
    final base = _quickSubjectSuggestions();
    final seen = base.map((s) => s.toLowerCase()).toSet();
    return [
      ...base,
      ...customSubjects.where((s) => !seen.contains(s.toLowerCase())),
    ];
  }

  List<String> _additionalSubjectSuggestions() {
    final pool = selectedClass == 10
        ? const [
            'Sanskrit',
            'Physical Education',
            'Home Science',
            'Drawing / Fine Arts',
            'Commerce',
            'Agriculture',
            'Marathi',
            'Gujarati',
            'Tamil',
            'Telugu',
            'Bengali',
            'Urdu',
            'Punjabi',
          ]
        : const [
            'Physical Education',
            'Psychology',
            'Sociology',
            'Sanskrit',
            'Home Science',
            'Fine Arts',
            'Agriculture',
            'Informatics Practices',
            'Legal Studies',
            'Entrepreneurship',
          ];
    final existingLower =
        _allAvailableSubjects().map((s) => s.toLowerCase()).toSet();
    return pool.where((s) => !existingLower.contains(s.toLowerCase())).toList();
  }

  void _addCustomSubject({String? preset, bool silentIfDuplicate = false}) {
    final raw = (preset ?? customSubjectController.text)
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ');
    if (raw.isEmpty) {
      if (!silentIfDuplicate) {
        setState(() => customSubjectError = 'Please enter a subject name.');
      }
      return;
    }
    if (raw.length > 50) {
      if (!silentIfDuplicate) {
        setState(
            () => customSubjectError = 'Subject name should be 50 characters or fewer.');
      }
      return;
    }

    final lower = raw.toLowerCase();
    final allAvailable = _allAvailableSubjects();
    final existingMatch = allAvailable.cast<String?>().firstWhere(
          (s) => s != null && s.toLowerCase() == lower,
          orElse: () => null,
        );

    if (existingMatch != null) {
      final alreadySelected =
          selectedSubjects.any((s) => s.toLowerCase() == lower);
      setState(() {
        if (!alreadySelected) {
          selectedSubjects.add(existingMatch);
          customSubjectError = null;
          if (preset == null) customSubjectController.clear();
        } else if (!silentIfDuplicate) {
          customSubjectError = '"$existingMatch" is already in your subjects.';
        }
      });
      return;
    }

    setState(() {
      customSubjects.add(raw);
      selectedSubjects.add(raw);
      customSubjectError = null;
      if (preset == null) customSubjectController.clear();
    });
  }

  void _removeCustomSubject(String sub) {
    final isSelected = selectedSubjects.contains(sub);
    if (isSelected && selectedSubjects.length <= 1) {
      setState(() {
        customSubjectError = 'Keep at least one subject selected.';
      });
      return;
    }
    setState(() {
      customSubjects.remove(sub);
      selectedSubjects.remove(sub);
      customSubjectError = null;
    });
  }

  @override
  void dispose() {
    nameController.dispose();
    schoolController.dispose();
    prevPercentageController.dispose();
    customSubjectController.dispose();
    customSubjectFocusNode.dispose();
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
      final rawData = res['data'];
      final serverPlan = (rawData is Map && rawData['study_plan'] is Map)
          ? Map<String, dynamic>.from(rawData['study_plan'] as Map)
          : null;
      setState(() {
        if (serverPlan != null) {
          _backendStudyPlan = serverPlan;
        }
        if (goToPlanReveal) {
          _activeRoadmap = _backendStudyPlan != null
              ? _roadmapFromBackendPlan(_backendStudyPlan!)
              : _pickRandomRoadmap();
        }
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
    final presetSubjects = _quickSubjectSuggestions();
    final presetSetLower = presetSubjects.map((s) => s.toLowerCase()).toSet();
    final availableSubjects = _allAvailableSubjects();
    final extraSuggestions = _additionalSubjectSuggestions().take(6).toList();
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
        Center(
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: List.generate(avatarOptions.length, (i) {
              final isSel = selectedAvatarIndex == i;
              return GestureDetector(
                onTap: () => setState(() => selectedAvatarIndex = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSel ? AppColors.primaryAction : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                  child: StudentAvatar(
                    avatarIndex: i,
                    size: 52,
                    showBorder: !isSel,
                  ),
                ),
              );
            }),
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
                    final defaults =
                        _defaultSubjectsForClassAndStream(c, selectedStream);
                    selectedSubjects = [
                      ...defaults,
                      ...customSubjects.where(
                        (s) => !defaults
                            .any((d) => d.toLowerCase() == s.toLowerCase()),
                      ),
                    ];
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
                    final defaults = _defaultSubjectsForClassAndStream(12, st);
                    selectedSubjects = [
                      ...defaults,
                      ...customSubjects.where(
                        (s) => !defaults
                            .any((d) => d.toLowerCase() == s.toLowerCase()),
                      ),
                    ];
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
        TextField(
          key: const Key('previous_percentage_input'),
          controller: prevPercentageController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}\.?\d{0,2}')),
          ],
          style: GoogleFonts.inter(fontSize: 14, color: AppColors.textDark),
          decoration: InputDecoration(
            labelText: selectedClass == 10
                ? 'Previous Class (9th) Percentage %'
                : 'Previous Class (11th) Percentage %',
            hintText: 'e.g. 82.5',
            prefixIcon: const Icon(Icons.percent_rounded, size: 20),
            suffixText: '%',
          ),
        ),

        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Your Subjects',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted,
              ),
            ),
            Text(
              '${selectedSubjects.length} selected',
              style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
        if (selectedBoard == 'State Board') ...[
          const SizedBox(height: 3),
          Text(
            'Have an additional State Board subject? Tap "+ Add Subject" to include it.',
            style: GoogleFonts.inter(
              fontSize: 11.5,
              color: AppColors.textMuted,
            ),
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ...availableSubjects.map((sub) {
              final sel = selectedSubjects.contains(sub);
              final isCustom = !presetSetLower.contains(sub.toLowerCase());
              if (isCustom) {
                return InputChip(
                  label: Text(sub),
                  selected: sel,
                  showCheckmark: true,
                  selectedColor: AppColors.lavenderTint,
                  checkmarkColor: AppColors.primaryText,
                  deleteIcon: Icon(
                    Icons.close_rounded,
                    size: 15,
                    color: AppColors.textMuted,
                  ),
                  deleteButtonTooltipMessage: 'Remove subject',
                  onDeleted: () => _removeCustomSubject(sub),
                  labelStyle: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: sel ? FontWeight.w600 : FontWeight.w500,
                    color: AppColors.textDark,
                  ),
                  onSelected: (v) {
                    setState(() {
                      customSubjectError = null;
                      if (v && !selectedSubjects.contains(sub)) {
                        selectedSubjects.add(sub);
                      } else if (!v && selectedSubjects.length > 1) {
                        selectedSubjects.remove(sub);
                      }
                    });
                  },
                );
              }
              return FilterChip(
                label: Text(sub),
                selected: sel,
                selectedColor: AppColors.lavenderTint,
                checkmarkColor: AppColors.primaryText,
                labelStyle: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: sel ? FontWeight.w600 : FontWeight.w500,
                  color: AppColors.textDark,
                ),
                onSelected: (v) {
                  setState(() {
                    customSubjectError = null;
                    if (v && !selectedSubjects.contains(sub)) {
                      selectedSubjects.add(sub);
                    } else if (!v && selectedSubjects.length > 1) {
                      selectedSubjects.remove(sub);
                    }
                  });
                },
              );
            }),
            ActionChip(
              key: const Key('add_subject_chip'),
              avatar: Icon(
                showCustomSubjectInput ? Icons.close_rounded : Icons.add_rounded,
                size: 16,
                color: AppColors.primaryText,
              ),
              label: Text(showCustomSubjectInput ? 'Close' : 'Add Subject'),
              backgroundColor: AppColors.paperCard,
              side: BorderSide(
                color: AppColors.primaryAction.withOpacity(0.55),
                width: 1.2,
              ),
              labelStyle: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryText,
              ),
              onPressed: () {
                setState(() {
                  showCustomSubjectInput = !showCustomSubjectInput;
                  customSubjectError = null;
                });
                if (showCustomSubjectInput) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) customSubjectFocusNode.requestFocus();
                  });
                }
              },
            ),
          ],
        ),
        if (showCustomSubjectInput) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.lavenderSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderHighlight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('custom_subject_input'),
                        controller: customSubjectController,
                        focusNode: customSubjectFocusNode,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _addCustomSubject(),
                        onChanged: (_) {
                          if (customSubjectError != null) {
                            setState(() => customSubjectError = null);
                          }
                        },
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          color: AppColors.textDark,
                        ),
                        decoration: InputDecoration(
                          hintText: 'e.g. Sanskrit, Marathi, Drawing, Physical Ed.',
                          hintStyle: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: AppColors.textSubtle,
                          ),
                          isDense: true,
                          filled: true,
                          fillColor: AppColors.paperCard,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: AppColors.rule),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: AppColors.rule),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: AppColors.primaryAction,
                              width: 1.4,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 42,
                      child: ElevatedButton(
                        key: const Key('confirm_add_subject_btn'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryAction,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => _addCustomSubject(),
                        child: Text(
                          'Add',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (customSubjectError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    customSubjectError!,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: AppColors.errorText,
                    ),
                  ),
                ],
                if (extraSuggestions.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Quick add additional subjects:',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: extraSuggestions.map((sub) {
                      return ActionChip(
                        label: Text('+ $sub'),
                        backgroundColor: AppColors.paperCard,
                        side: BorderSide(color: AppColors.rule),
                        visualDensity: VisualDensity.compact,
                        labelStyle: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textDark,
                        ),
                        onPressed: () => _addCustomSubject(preset: sub),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
        ] else if (customSubjectError != null) ...[
          const SizedBox(height: 6),
          Text(
            customSubjectError!,
            style: GoogleFonts.inter(
              fontSize: 11.5,
              color: AppColors.errorText,
            ),
          ),
        ],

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
          'Upload Your Marksheet',
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 8),

        // ── Subtitle (Strictly English Instructions) ──
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Text(
            'Upload a clear photo or PDF of your own Class ${selectedClass == 10 ? "9th/10th" : "11th/12th"} marksheet. We will verify your student name and extract your subject-wise marks automatically.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
              color: AppColors.textMuted,
              height: 1.4,
            ),
          ),
        ),
        const SizedBox(height: 24),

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
                          'Verifying name & extracting marks...',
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
                          'Upload Marksheet',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryText,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '(PDF / JPG / PNG · Student name & marks must be visible)',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: 12,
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
                label: 'Take Photo',
                onTap: isUploading ? () {} : () => _pickFile(true, false),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _buildSecondaryActionButton(
                icon: Icons.folder_open_rounded,
                label: 'Choose File',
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
                'Your marksheet is secure and only used to verify your name and build your personalized study plan.',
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
            'Continue with Sample Data →',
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
          children: _allAvailableSubjects()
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
  // Screen 7: Your Personalized Study Roadmap (10 Randomized Plans)
  // ══════════════════════════════════════════════════════════════
  Widget _buildPersonalizedRoadmapScreen() {
    _activeRoadmap ??= _pickRandomRoadmap();
    final roadmapTag = (_activeRoadmap!['tag'] ?? 'Personalized Track').toString();
    final phases = (_activeRoadmap!['phases'] as List).cast<Map<String, dynamic>>();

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
        const SizedBox(height: 12),

        // Strategy badge + Shuffle Plan button
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.lavenderTint,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.borderHighlight),
                ),
                child: Text(
                  roadmapTag.toLowerCase().contains('class $selectedClass')
                      ? roadmapTag
                      : 'Class $selectedClass · $roadmapTag',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryText,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: () {
                setState(() {
                  _activeRoadmap = _pickRandomRoadmap();
                });
              },
              icon: Icon(Icons.shuffle_rounded, size: 15, color: AppColors.primaryText),
              label: Text(
                'Try Another',
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // ── Roadmap Timeline (Phases 1, 2, 3) ──
        for (int i = 0; i < phases.length; i++)
          _buildRoadmapPhaseItem(
            phaseNumber: phases[i]['title'].toString(),
            duration: phases[i]['duration'].toString(),
            isFirst: i == 0,
            isLast: i == phases.length - 1,
            topics: List<String>.from(phases[i]['topics'] as List),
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
